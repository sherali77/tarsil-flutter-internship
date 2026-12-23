import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DatabaseService buildDb(String dbName) {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue, dbName: dbName);
  return db;
}

Item testItem() => Item(
  localId: 'item-1',
  name: 'Laptop',
  price: 1000,
  sku: 'LAP-01',
  stock: 5,
);

HandOverModel testHandover({String itemLocalId = 'item-1'}) => HandOverModel(
  id: 'handover-1',
  itemLocalId: itemLocalId,
  recepientName: 'Ali',
  latitude: 31.5204,
  longitude: 74.3587,
  acuracymeters: 12.5,
  signatureBase64: 'abc',
  createdAt: DateTime.parse('2026-12-11T10:00:00.000'),
  syncStatus: 'pending',
  remoteId: null,
  lastError: null,
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Handover save and read', () {
    late DatabaseService db;

    setUp(() => db = buildDb(inMemoryDatabasePath));
    tearDown(() => db.close());

    test('refresh keeps items that have handovers', () async {
      final oldItem = testItem().copyWith(
        remoteId: 'remote-1',
        syncStatus: 'synced',
      );

      await db.addItem(oldItem);
      await db.addHandover(testHandover());

      final newRemoteItem = Item(
        localId: 'new-item',
        remoteId: 'remote-2',
        name: 'Keyboard',
        price: 500,
        sku: 'KEY-01',
        stock: 10,
        syncStatus: 'synced',
      );

      await db.applyRemoteItems([newRemoteItem], []);

      final items = await db.getAllItems();

      expect(items.length, 2);
      expect(items.any((item) => item.localId == 'item-1'), isTrue);
      expect(items.any((item) => item.remoteId == 'remote-2'), isTrue);
    });

    test('saved handover is read back with the same fields', () async {
      await db.addItem(testItem());
      await db.addHandover(testHandover());

      final saved = await db.getHandoverById('handover-1');

      expect(saved, isNotNull);
      expect(saved!.itemLocalId, 'item-1');
      expect(saved.recepientName, 'Ali');
      expect(saved.latitude, 31.5204);
      expect(saved.longitude, 74.3587);
      expect(saved.acuracymeters, 12.5);
      expect(saved.signatureBase64, 'abc');
      expect(saved.syncStatus, 'pending');
    });

    test('handover without location can be saved', () async {
      await db.addItem(testItem());
      final noLocation = HandOverModel(
        id: 'handover-2',
        itemLocalId: 'item-1',
        recepientName: 'Sara',
        latitude: null,
        longitude: null,
        acuracymeters: null,
        signatureBase64: 'abc',
        createdAt: DateTime.now(),
        syncStatus: 'pending',
        remoteId: null,
        lastError: null,
      );

      await db.addHandover(noLocation);
      final saved = await db.getHandoverById('handover-2');

      expect(saved!.latitude, isNull);
      expect(saved.longitude, isNull);
      expect(saved.acuracymeters, isNull);
    });

    test('handover with a missing item is rejected', () async {
      await expectLater(
        db.addHandover(testHandover(itemLocalId: 'item-jo-hai-hi-nahi')),
        throwsA(isA<DataBaseException>()),
      );

      final raw = await db.database;
      final rows = await raw.query('handover');
      expect(rows, isEmpty);
    });
  });

  group('Migration v3 -> v6', () {
    const dbName = 'upgrade_test.db';

    test('old v3 database upgrades to v6 without losing items', () async {
      final path = join(await getDatabasesPath(), dbName);
      await deleteDatabase(path);

      final old = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (d, _) async {
            await d.execute('''
              CREATE TABLE inventory (
                localId TEXT PRIMARY KEY NOT NULL,
                remoteId TEXT,
                name TEXT NOT NULL,
                price INTEGER NOT NULL,
                sku TEXT NOT NULL COLLATE NOCASE UNIQUE,
                stock INTEGER NOT NULL,
                updatedAt TEXT NOT NULL,
                syncStatus TEXT NOT NULL
              )
            ''');
            await d.execute('''
              CREATE TABLE sync_queue (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                localId TEXT NOT NULL,
                remoteId TEXT,
                operation TEXT NOT NULL,
                payload TEXT,
                status TEXT NOT NULL DEFAULT 'pending',
                createdAt TEXT NOT NULL,
                lastError TEXT
              )
            ''');
          },
        ),
      );
      await old.insert('inventory', testItem().toDbmap());
      await old.close();

      final db = buildDb(dbName);
      final raw = await db.database;

      expect(await raw.getVersion(), 6);

      final items = await db.getAllItems();
      expect(items.length, 1);
      expect(items.first.localId, 'item-1');

      final tables = await raw.query(
        'sqlite_master',
        where: 'type = ? AND name = ?',
        whereArgs: ['table', 'handover'],
      );
      expect(tables, isNotEmpty);
      final cols = (await raw.rawQuery('PRAGMA table_info(handover)'))
          .map((r) => r['name'])
          .toList();
      expect(cols, containsAll(['remoteId', 'lastError']));

      await db.addHandover(testHandover());
      expect(await db.getHandoverById('handover-1'), isNotNull);

      await db.close();
      await deleteDatabase(path);
    });
  });
}

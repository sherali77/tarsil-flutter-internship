import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DatabaseService buildDb(String dbName) {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue, dbName: dbName);
  return db;
}

// Opens a database at an old version with the schema of that version,
// fills it, closes it, and returns its path.
Future<String> makeOldDb(
  String name,
  int version,
  Future<void> Function(Database d) create,
) async {
  final path = join(await getDatabasesPath(), name);
  await deleteDatabase(path);
  final old = await databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: (d, _) => create(d),
    ),
  );
  await old.close();
  return path;
}

const v1Inventory = '''
  CREATE TABLE inventory (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    price INTEGER NOT NULL,
    sku TEXT NOT NULL,
    stock INTEGER NOT NULL,
    updatedAt TEXT NOT NULL
  )
''';

const v5Inventory = '''
  CREATE TABLE inventory (
    localId TEXT PRIMARY KEY NOT NULL,
    remoteId TEXT,
    name TEXT NOT NULL,
    price REAL NOT NULL,
    sku TEXT NOT NULL,
    stock INT NOT NULL,
    updatedAt TEXT NOT NULL,
    syncStatus TEXT NOT NULL
  )
''';

const v5Queue = '''
  CREATE TABLE sync_queue (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    localId TEXT NOT NULL,
    remoteId TEXT,
    operation TEXT NOT NULL,
    payload TEXT,
    status TEXT NOT NULL DEFAULT 'pending',
    createdAt TEXT NOT NULL,
    lastError TEXT,
    entityType TEXT NOT NULL DEFAULT 'item'
  )
''';

const v5Handover = '''
  CREATE TABLE handover (
    id TEXT PRIMARY KEY NOT NULL,
    itemLocalId TEXT NOT NULL REFERENCES inventory(localId),
    recepientName TEXT NOT NULL,
    signatureBase64 TEXT NOT NULL,
    latitude REAL,
    longitude REAL,
    acuracymeters REAL,
    syncStatus TEXT NOT NULL DEFAULT 'pending',
    createdAt TEXT NOT NULL,
    remoteId TEXT,
    lastError TEXT
  )
''';

Future<List<String>> uniqueIndexes(Database raw) async {
  final rows = await raw.rawQuery('PRAGMA index_list(inventory)');
  return rows
      .where((r) => r['unique'] == 1)
      .map((r) => r['name'].toString())
      .toList();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'v1 with duplicate SKUs upgrades without crashing or losing items',
    () async {
      const name = 'v1_duplicates.db';
      final path = await makeOldDb(name, 1, (d) async {
        await d.execute(v1Inventory);
        for (final sku in ['LAP-1', 'lap-1']) {
          await d.insert('inventory', {
            'name': 'Laptop',
            'price': 1000,
            'sku': sku,
            'stock': 1,
            'updatedAt': '2026-01-01T00:00:00.000',
          });
        }
      });

      final db = buildDb(name);
      final raw = await db.database;
      expect(await raw.getVersion(), 6);

      final items = await db.getAllItems();
      expect(items.length, 2);
      final skus = items.map((i) => i.sku.toLowerCase()).toSet();
      expect(skus.length, 2, reason: 'SKUs must be unique after the upgrade');
      expect(items.any((i) => i.sku == 'LAP-1'), isTrue);

      await db.close();
      await deleteDatabase(path);
    },
  );

  test('v1 items get a create op so they can sync', () async {
    const name = 'v1_orphans.db';
    final path = await makeOldDb(name, 1, (d) async {
      await d.execute(v1Inventory);
      await d.insert('inventory', {
        'name': 'Pen',
        'price': 50,
        'sku': 'PEN-1',
        'stock': 3,
        'updatedAt': '2026-01-01T00:00:00.000',
      });
    });

    late final DatabaseService db;
    final queue = SyncQueueService(() => db.database);
    db = DatabaseService(queue: queue, dbName: name);

    final ops = await queue.getPendingOp();
    expect(ops.length, 1);
    expect(ops.single.localId, 'legacy-1');
    expect(ops.single.operation, 'create');
    expect(ops.single.entityType, 'item');
    expect(ops.single.toItem().sku, 'PEN-1');

    await db.close();
    await deleteDatabase(path);
  });

  test('v5 fresh install with duplicate SKUs: renamed and queued', () async {
    const name = 'v5_duplicates.db';
    final path = await makeOldDb(name, 5, (d) async {
      await d.execute(v5Inventory);
      await d.execute(v5Queue);
      await d.execute(v5Handover);
      // Synced item and a synced duplicate.
      await d.insert('inventory', {
        'localId': 'a',
        'remoteId': '5',
        'name': 'A',
        'price': 1,
        'sku': 'SKU',
        'stock': 1,
        'updatedAt': '2026-01-01T00:00:00.000',
        'syncStatus': 'synced',
      });
      await d.insert('inventory', {
        'localId': 'b',
        'remoteId': '7',
        'name': 'B',
        'price': 1,
        'sku': 'sku',
        'stock': 1,
        'updatedAt': '2026-01-01T00:00:00.000',
        'syncStatus': 'synced',
      });
    });

    late final DatabaseService db;
    final queue = SyncQueueService(() => db.database);
    db = DatabaseService(queue: queue, dbName: name);

    final a = await db.getItemById('a');
    final b = await db.getItemById('b');
    expect(a!.sku, 'SKU');
    expect(a.syncStatus, 'synced');
    expect(b!.sku, 'sku-2');
    expect(b.syncStatus, 'pending');

    // The renamed item already on the server gets an update op.
    final ops = await queue.getPendingOp();
    expect(ops.length, 1);
    expect(ops.single.localId, 'b');
    expect(ops.single.operation, 'update');
    expect(ops.single.toItem().sku, 'sku-2');

    await db.close();
    await deleteDatabase(path);
  });

  test('v5 handover without a queue op is queued after the upgrade', () async {
    const name = 'v5_orphan_handover.db';
    final path = await makeOldDb(name, 5, (d) async {
      await d.execute(v5Inventory);
      await d.execute(v5Queue);
      await d.execute(v5Handover);
      await d.insert('inventory', {
        'localId': 'item-1',
        'remoteId': '10',
        'name': 'Laptop',
        'price': 1000,
        'sku': 'LAP-01',
        'stock': 5,
        'updatedAt': '2026-01-01T00:00:00.000',
        'syncStatus': 'synced',
      });
      await d.insert('handover', {
        'id': 'h-1',
        'itemLocalId': 'item-1',
        'recepientName': 'Ali',
        'signatureBase64': 'abc',
        'syncStatus': 'failed',
        'createdAt': '2026-01-01T00:00:00.000',
      });
      // Already synced: must NOT be queued again.
      await d.insert('handover', {
        'id': 'h-2',
        'itemLocalId': 'item-1',
        'recepientName': 'Sara',
        'signatureBase64': 'abc',
        'syncStatus': 'synced',
        'remoteId': '99',
        'createdAt': '2026-01-02T00:00:00.000',
      });
    });

    late final DatabaseService db;
    final queue = SyncQueueService(() => db.database);
    db = DatabaseService(queue: queue, dbName: name);

    final ops = await queue.getPendingOp();
    expect(ops.length, 1);
    expect(ops.single.localId, 'h-1');
    expect(ops.single.entityType, 'handover');
    expect(ops.single.payload, isNull);
    expect((await db.getHandoverById('h-1'))!.syncStatus, 'pending');

    await db.close();
    await deleteDatabase(path);
  });

  test(
    'fresh install and upgraded install both have the unique SKU index',
    () async {
      final fresh = buildDb(inMemoryDatabasePath);
      final freshRaw = await fresh.database;
      expect(
        await uniqueIndexes(freshRaw),
        contains('idx_inventory_sku_nocase'),
      );

      const name = 'v1_index.db';
      final path = await makeOldDb(name, 1, (d) => d.execute(v1Inventory));
      final upgraded = buildDb(name);
      final upgradedRaw = await upgraded.database;
      expect(
        await uniqueIndexes(upgradedRaw),
        contains('idx_inventory_sku_nocase'),
      );

      // A case-only duplicate is now rejected on a fresh install too.
      await freshRaw.insert('inventory', {
        'localId': 'x',
        'name': 'X',
        'price': 1,
        'sku': 'ABC',
        'stock': 1,
        'updatedAt': '2026-01-01T00:00:00.000',
        'syncStatus': 'pending',
      });
      await expectLater(
        freshRaw.insert('inventory', {
          'localId': 'y',
          'name': 'Y',
          'price': 1,
          'sku': 'abc',
          'stock': 1,
          'updatedAt': '2026-01-01T00:00:00.000',
          'syncStatus': 'pending',
        }),
        throwsA(isA<DatabaseException>()),
      );

      await fresh.close();
      await upgraded.close();
      await deleteDatabase(path);
    },
  );
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/http_client.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Rig {
  final DatabaseService db;
  final SyncQueueService queue;
  final ApiService api;
  final SyncService sync;
  final List<http.Request> calls;

  Rig(this.db, this.queue, this.api, this.sync, this.calls);
}

Rig makeRig(Future<http.Response> Function(http.Request) handler) {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);

  final calls = <http.Request>[];
  final fake = MockClient((request) {
    calls.add(request);
    return handler(request);
  });

  final api = ApiService(
    HttpClient(client: fake),
    baseUrl: 'https://fake.test/api',
  );
  final sync = SyncService(queue: queue, api: api, db: db);
  return Rig(db, queue, api, sync, calls);
}

Item syncedItem() => Item(
  localId: 'item-1',
  remoteId: '10', // server par ja chuka hai
  name: 'Laptop',
  price: 1000,
  sku: 'LAP-01',
  stock: 5,
  syncStatus: 'synced',
);

Item unsyncedItem() => Item(
  localId: 'item-1',
  name: 'Laptop',
  price: 1000,
  sku: 'LAP-01',
  stock: 5,
);

HandOverModel handover() => HandOverModel(
  id: 'handover-1',
  itemLocalId: 'item-1',
  recepientName: 'Ali',
  latitude: 31.5,
  longitude: 74.3,
  acuracymeters: 12.0,
  signatureBase64: 'abc',
  createdAt: DateTime.parse('2026-12-11T10:00:00.000'),
  remoteId: null,
  lastError: null,
);

http.Response json(Object body, [int code = 200]) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // =====================================================
  // 1) Migration v4 -> v6
  // =====================================================
  group('Migration v4 -> v6', () {
    const dbName = 'upgrade_v5_test.db';

    test('v4 data survives and new columns are added', () async {
      final path = join(await getDatabasesPath(), dbName);
      await deleteDatabase(path);
      final old = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (d, _) async {
            await d.execute('''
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
            await d.execute('''
              CREATE TABLE handover (
                id TEXT PRIMARY KEY NOT NULL,
                itemLocalId TEXT NOT NULL REFERENCES inventory(localId),
                recepientName TEXT NOT NULL,
                signatureBase64 TEXT NOT NULL,
                latitude REAL,
                longitude REAL,
                acuracymeters REAL,
                syncStatus TEXT NOT NULL DEFAULT 'pending',
                createdAt TEXT NOT NULL
              )
            ''');
          },
        ),
      );
      await old.insert('inventory', syncedItem().toDbmap());
      await old.insert('handover', {
        'id': 'handover-1',
        'itemLocalId': 'item-1',
        'recepientName': 'Ali',
        'signatureBase64': 'abc',
        'syncStatus': 'pending',
        'createdAt': '2026-12-11T10:00:00.000',
      });
      await old.insert('sync_queue', {
        'localId': 'item-1',
        'operation': 'create',
        'status': 'pending',
        'createdAt': '2026-12-11T10:00:00.000',
      });
      await old.close();
      late final DatabaseService db;
      final queue = SyncQueueService(() => db.database);
      db = DatabaseService(queue: queue, dbName: dbName);
      final raw = await db.database;

      expect(await raw.getVersion(), 6);

      // Purana data salamat
      expect((await db.getAllItems()).length, 1);
      final h = await db.getHandoverById('handover-1');
      expect(h, isNotNull);
      expect(h!.recepientName, 'Ali');

      // Naye columns maujood hain
      final handoverCols = (await raw.rawQuery('PRAGMA table_info(handover)'))
          .map((r) => r['name'])
          .toList();
      expect(handoverCols, containsAll(['remoteId', 'lastError']));

      // Purana queue op 'item' ban gaya (default)
      // v6: the v4 handover had no queue op, so the migration adds one.
      final ops = await queue.getPendingOp();
      expect(ops.length, 2);
      expect(ops.first.entityType, 'item');
      expect(ops.last.entityType, 'handover');
      expect(ops.last.localId, 'handover-1');

      await db.close();
      await deleteDatabase(path);
    });
  });

  // =====================================================
  // 2) addHandoverWithQueue (ek transaction)
  // =====================================================
  group('addHandoverWithQueue', () {
    late Rig rig;
    setUp(() => rig = makeRig((_) async => json({})));
    tearDown(() => rig.db.close());

    test('saves handover and one queue op together', () async {
      await rig.db.addItem(syncedItem());
      await rig.db.addHandoverWithQueue(handover());

      expect(await rig.db.getHandoverById('handover-1'), isNotNull);

      final ops = await rig.queue.getPendingOp();
      expect(ops.length, 1);
      expect(ops.first.entityType, 'handover');
      expect(ops.first.localId, 'handover-1');
      expect(ops.first.operation, 'create');
      // Signature queue mein copy nahi hota
      expect(ops.first.payload, isNull);
    });

    test('rolls back everything when the item does not exist', () async {
      // item add nahi kiya, FK fail hoga
      await expectLater(
        rig.db.addHandoverWithQueue(handover()),
        throwsA(isA<DataBaseException>()),
      );

      expect(await rig.db.getHandoverById('handover-1'), isNull);
      expect(await rig.queue.getPendingOp(), isEmpty);
    });
  });

  // =====================================================
  // 3) ApiService (fake HTTP, asli MockAPI nahi)
  // =====================================================
  group('ApiService handovers', () {
    test('createHandover posts to /handovers and returns server id', () async {
      final rig = makeRig((req) async => json({'id': '77'}, 201));

      final id = await rig.api.createHandover({'clientId': 'handover-1'});

      expect(id, '77');
      expect(rig.calls.single.method, 'POST');
      expect(rig.calls.single.url.path, '/api/handovers');
      await rig.db.close();
    });

    test('createHandover throws when server sends no id', () async {
      final rig = makeRig((req) async => json({'name': 'x'}, 201));

      await expectLater(
        rig.api.createHandover({'clientId': 'handover-1'}),
        throwsA(isA<ParsingException>()),
      );
      await rig.db.close();
    });

    test('findHandoverByClientId returns id on exact match', () async {
      final rig = makeRig(
        (req) async => json([
          {'id': '5', 'clientId': 'handover-10'},
          {'id': '6', 'clientId': 'handover-1'},
        ]),
      );

      expect(await rig.api.findHandoverByClientId('handover-1'), '6');
      await rig.db.close();
    });

    test(
      'findHandoverByClientId returns null on 404 (MockAPI no match)',
      () async {
        final rig = makeRig((req) async => http.Response('Not found', 404));

        expect(await rig.api.findHandoverByClientId('handover-1'), isNull);
        await rig.db.close();
      },
    );

    test('findHandoverByClientId returns null on empty list', () async {
      final rig = makeRig((req) async => json([]));

      expect(await rig.api.findHandoverByClientId('handover-1'), isNull);
      await rig.db.close();
    });
  });

  // =====================================================
  // 4) SyncService: handover ke 5 cases
  // =====================================================
  group('SyncService handover', () {
    test('1) success: server gets clean body, row becomes synced', () async {
      final rig = makeRig((req) async {
        if (req.method == 'GET') return http.Response('Not found', 404);
        return json({'id': 'srv-9'}, 201);
      });
      await rig.db.addItem(syncedItem());
      await rig.db.addHandoverWithQueue(handover());

      await rig.sync.syncPendingItems();

      final saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'synced');
      expect(saved.remoteId, 'srv-9');
      expect(await rig.queue.getPendingOp(), isEmpty);

      final post = rig.calls.firstWhere((r) => r.method == 'POST');
      final body = jsonDecode(post.body) as Map<String, dynamic>;
      expect(body['clientId'], 'handover-1');
      expect(body['itemRemoteId'], '10');
      expect(body['recipientName'], 'Ali');
      expect(body['accuracyMeters'], 12.0);
      expect(body.containsKey('syncStatus'), isFalse);
      expect(body.containsKey('lastError'), isFalse);
      expect(body.containsKey('itemLocalId'), isFalse);
      await rig.db.close();
    });

    test(
      '2) offline: stays pending, op stays in queue, error thrown',
      () async {
        final rig = makeRig((req) async {
          throw http.ClientException('no internet');
        });
        await rig.db.addItem(syncedItem());
        await rig.db.addHandoverWithQueue(handover());

        await expectLater(
          rig.sync.syncPendingItems(),
          throwsA(isA<NetworkException>()),
        );

        final saved = await rig.db.getHandoverById('handover-1');
        expect(saved!.syncStatus, 'pending');
        final ops = await rig.queue.getPendingOp();
        expect(ops.length, 1);
        expect(ops.first.status, 'pending');
        await rig.db.close();
      },
    );

    test('3) item not synced yet: no HTTP call, stays pending', () async {
      final rig = makeRig((req) async => json({'id': 'x'}));
      await rig.db.addItem(unsyncedItem());
      await rig.db.addHandoverWithQueue(handover());

      await rig.sync.syncPendingItems();

      expect(rig.calls, isEmpty);
      final saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'pending');
      expect(saved.lastError, isNotNull);
      expect(await rig.queue.getPendingOp(), isNotEmpty);
      await rig.db.close();
    });

    test('4) server error: marked failed with reason', () async {
      final rig = makeRig((req) async {
        if (req.method == 'GET') return http.Response('Not found', 404);
        return http.Response('boom', 500);
      });
      await rig.db.addItem(syncedItem());
      await rig.db.addHandoverWithQueue(handover());

      await expectLater(
        rig.sync.syncPendingItems(),
        throwsA(isA<ServerException>()),
      );

      final saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'failed');
      expect(saved.lastError, isNotEmpty);
      final ops = await rig.queue.getPendingOp();
      expect(ops.single.status, 'failed');
      await rig.db.close();
    });

    test(
      '5) already on server: no duplicate POST, just marks synced',
      () async {
        final rig = makeRig((req) async {
          if (req.method == 'GET') {
            return json([
              {'id': 'srv-5', 'clientId': 'handover-1'},
            ]);
          }
          return json({'id': 'should-not-be-used'}, 201);
        });
        await rig.db.addItem(syncedItem());
        await rig.db.addHandoverWithQueue(handover());

        await rig.sync.syncPendingItems();

        expect(rig.calls.where((r) => r.method == 'POST'), isEmpty);
        final saved = await rig.db.getHandoverById('handover-1');
        expect(saved!.syncStatus, 'synced');
        expect(saved.remoteId, 'srv-5');
        expect(await rig.queue.getPendingOp(), isEmpty);
        await rig.db.close();
      },
    );
  });
}

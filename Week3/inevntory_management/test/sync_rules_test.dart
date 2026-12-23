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
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// A small in-memory MockAPI. Tests change its fields to cause failures.
class FakeServer {
  final List<Map<String, dynamic>> items = [];
  final List<Map<String, dynamic>> handovers = [];
  final List<String> calls = []; // for example "POST /items"

  bool offline = false;
  bool loseNextItemResponse = false;
  final Set<String> rejectedSkus = {};

  Future<http.Response> handle(http.Request req) async {
    final parts = req.url.pathSegments.skip(1).toList(); // skip "api"
    calls.add('${req.method} /${parts.join('/')}');
    if (offline) throw http.ClientException('no internet');

    final table = parts.first == 'items' ? items : handovers;
    switch (req.method) {
      case 'GET':
        final clientId = req.url.queryParameters['clientId'];
        if (clientId == null) return _json(table);
        return _json(table.where((r) => r['clientId'] == clientId).toList());

      case 'POST':
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (rejectedSkus.contains(body['sku'])) return _json({}, 400);
        final row = {...body, 'id': '${table.length + 1}'};
        table.add(row);
        if (table == items && loseNextItemResponse) {
          loseNextItemResponse = false;
          throw http.ClientException('response lost');
        }
        return _json(row, 201);

      case 'PATCH':
        final row = table.where((r) => r['id'] == parts.last).firstOrNull;
        if (row == null) return _json('Not found', 404);
        row.addAll(jsonDecode(req.body) as Map<String, dynamic>);
        return _json(row);

      case 'DELETE':
        final before = table.length;
        table.removeWhere((r) => r['id'] == parts.last);
        return table.length == before ? _json('Not found', 404) : _json({});
    }
    return _json({}, 500);
  }

  http.Response _json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json'},
  );
}

Item newItem(String id, {String? sku, String name = 'Laptop'}) =>
    Item(localId: id, name: name, price: 1000, sku: sku ?? 'SKU-$id', stock: 5);

Item syncedItem(String id, String remoteId) =>
    newItem(id).copyWith(remoteId: remoteId, syncStatus: 'synced');

HandOverModel newHandover(String id, String itemId) => HandOverModel(
  id: id,
  itemLocalId: itemId,
  recepientName: 'Ali',
  signatureBase64: 'abc',
  latitude: null,
  longitude: null,
  acuracymeters: null,
  remoteId: null,
  lastError: null,
);

void main() {
  late FakeServer server;
  late DatabaseService db;
  late SyncQueueService queue;
  late ApiService api;
  late SyncService sync;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    server = FakeServer();
    late final DatabaseService database;
    queue = SyncQueueService(() => database.database);
    database = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);
    db = database;
    api = ApiService(
      HttpClient(client: MockClient(server.handle)),
      baseUrl: 'https://fake.test/api',
    );
    sync = SyncService(queue: queue, api: api, db: db);
  });

  tearDown(() => db.close());

  Future<void> refresh() async {
    final fetched = await api.getAllItems();
    await db.applyRemoteItems(fetched.items, fetched.skippedIds);
  }

  group('Item sync', () {
    test('a new item is uploaded and becomes synced', () async {
      await db.addItemWithQueue(newItem('a'));

      await sync.syncPendingItems();

      final saved = await db.getItemById('a');
      expect(saved!.syncStatus, 'synced');
      expect(saved.remoteId, '1');
      expect(server.items.single['clientId'], 'a');
      expect(await queue.getPendingOp(), isEmpty);
    });

    test('one rejected item does not block another item', () async {
      server.rejectedSkus.add('BAD');
      await db.addItemWithQueue(newItem('bad', sku: 'BAD'));
      await db.addItemWithQueue(newItem('good', sku: 'GOOD'));

      await expectLater(
        sync.syncPendingItems(),
        throwsA(isA<ValidationException>()),
      );

      expect((await db.getItemById('bad'))!.syncStatus, 'failed');
      expect((await db.getItemById('good'))!.syncStatus, 'synced');
      final failed = await queue.getFailed();
      expect(failed.single.localId, 'bad');
      expect(failed.single.lastError, isNotEmpty);
    });

    test(
      'after a failed create, the update of that item is not sent',
      () async {
        server.rejectedSkus.add('BAD');
        final item = newItem('bad', sku: 'BAD');
        await db.addItemWithQueue(item);
        await db.updateItemWithQueue(item.copyWith(name: 'New name'));

        await expectLater(
          sync.syncPendingItems(),
          throwsA(isA<ValidationException>()),
        );

        expect(server.calls, ['GET /items', 'POST /items']);
        expect((await queue.getPendingOp()).length, 2);
      },
    );

    test('offline: sync stops at once and everything stays pending', () async {
      server.offline = true;
      await db.addItemWithQueue(newItem('a'));
      await db.addItemWithQueue(newItem('b'));

      await expectLater(
        sync.syncPendingItems(),
        throwsA(isA<NetworkException>()),
      );

      expect(server.calls.length, 1);
      expect((await db.getItemById('a'))!.syncStatus, 'pending');
      expect((await db.getItemById('b'))!.syncStatus, 'pending');
      expect(await queue.getFailed(), isEmpty);

      server.offline = false;
      await sync.syncPendingItems();
      expect(server.items.length, 2);
      expect((await db.getItemById('b'))!.syncStatus, 'synced');
    });

    test('many offline edits send only the last one', () async {
      await db.addItem(syncedItem('a', '1'));
      server.items.add({...syncedItem('a', '1').toApimap(), 'id': '1'});
      for (final name in ['One', 'Two', 'Three']) {
        await db.updateItemWithQueue(newItem('a', name: name));
      }

      expect((await queue.getPendingOp()).length, 1);
      await sync.syncPendingItems();

      expect(server.calls, ['PATCH /items/1']);
      expect(server.items.single['name'], 'Three');
    });

    test(
      'an op left as syncing by a closed app runs on the next sync',
      () async {
        await db.addItemWithQueue(newItem('a'));
        final op = (await queue.getPendingOp()).single;
        await queue.editQueue(id: op.id!, status: 'syncing');

        await sync.syncPendingItems();

        expect((await db.getItemById('a'))!.syncStatus, 'synced');
        expect(await queue.getPendingOp(), isEmpty);
      },
    );

    test('lost response on item create does not make a duplicate', () async {
      server.loseNextItemResponse = true;
      await db.addItemWithQueue(newItem('a'));

      await expectLater(
        sync.syncPendingItems(),
        throwsA(isA<NetworkException>()),
      );
      expect(server.items.length, 1);
      await sync.syncPendingItems();

      expect(server.items.length, 1);
      final saved = await db.getItemById('a');
      expect(saved!.syncStatus, 'synced');
      expect(saved.remoteId, '1');
      expect(await queue.getPendingOp(), isEmpty);
    });

    test(
      'refresh after a lost response links the item, no local copy',
      () async {
        server.loseNextItemResponse = true;
        final item = newItem('a');
        await db.addItemWithQueue(item);
        await expectLater(
          sync.syncPendingItems(),
          throwsA(isA<NetworkException>()),
        );
        // Edited before the refresh, so the SKU no longer matches the server.
        await db.updateItemWithQueue(item.copyWith(sku: 'NEW-SKU'));

        await refresh();

        final linked = (await db.getAllItems()).single;
        expect(linked.localId, 'a');
        expect(linked.remoteId, '1');
        expect(linked.sku, 'NEW-SKU');
        expect(linked.syncStatus, 'pending');

        await sync.syncPendingItems();
        expect(server.items.single['sku'], 'NEW-SKU');
        expect((await db.getItemById('a'))!.syncStatus, 'synced');
      },
    );
  });

  group('Item and handover together', () {
    test('offline item and handover sync in one run, item first', () async {
      await db.addItemWithQueue(newItem('a'));
      await db.addHandoverWithQueue(newHandover('h1', 'a'));

      await sync.syncPendingItems();

      expect(server.calls, [
        'GET /items',
        'POST /items',
        'GET /handovers',
        'POST /handovers',
      ]);
      expect(server.handovers.single['itemRemoteId'], '1');
      expect((await db.getHandoverById('h1'))!.syncStatus, 'synced');
    });

    test('a handover is not sent when its item upload fails', () async {
      server.rejectedSkus.add('BAD');
      await db.addItemWithQueue(newItem('a', sku: 'BAD'));
      await db.addHandoverWithQueue(newHandover('h1', 'a'));

      await expectLater(
        sync.syncPendingItems(),
        throwsA(isA<ValidationException>()),
      );

      expect(server.calls, ['GET /items', 'POST /items']);
      final saved = await db.getHandoverById('h1');
      expect(saved!.syncStatus, 'pending');
      expect(saved.lastError, isNotEmpty);
    });
  });

  group('Delete', () {
    test('an item with a pending handover cannot be deleted', () async {
      await db.addItem(syncedItem('a', '1'));
      await db.addHandoverWithQueue(newHandover('h1', 'a'));

      await expectLater(
        db.deleteItemWithQueue('a'),
        throwsA(isA<ConflictExceptions>()),
      );

      expect(await db.getItemById('a'), isNotNull);
      expect(await db.getHandoverById('h1'), isNotNull);
      expect(await queue.getPendingDeletes(), isEmpty);
    });

    test('an item that never synced leaves nothing in the queue', () async {
      await db.addItemWithQueue(newItem('a'));
      await db.deleteItemWithQueue('a');

      await sync.syncPendingItems();

      expect(server.calls, isEmpty);
      expect(await queue.getPendingOp(), isEmpty);
    });

    test('404 on delete counts as done', () async {
      await db.addItem(syncedItem('a', '99'));
      await db.deleteItemWithQueue('a');

      await sync.syncPendingItems();

      expect(server.calls, ['DELETE /items/99']);
      expect(await queue.getPendingOp(), isEmpty);
    });
  });

  group('Refresh from server', () {
    test('does not overwrite a local edit that is still pending', () async {
      await db.addItem(syncedItem('a', '1'));
      server.items.add({...syncedItem('a', '1').toApimap(), 'id': '1'});
      await db.updateItemWithQueue(newItem('a', name: 'My edit'));

      await refresh();

      final saved = await db.getItemById('a');
      expect(saved!.name, 'My edit');
      expect(saved.syncStatus, 'pending');
    });

    test('does not bring back an item that is waiting for delete', () async {
      await db.addItem(syncedItem('a', '1'));
      server.items.add({...syncedItem('a', '1').toApimap(), 'id': '1'});
      await db.deleteItemWithQueue('a');

      await refresh();

      expect(await db.getAllItems(), isEmpty);
    });

    test('removes a synced item that is gone from the server', () async {
      await db.addItem(syncedItem('a', '1'));

      await refresh();

      expect(await db.getAllItems(), isEmpty);
    });

    test('a broken server record does not delete the local item', () async {
      await db.addItem(syncedItem('a', '1'));
      server.items.add({'id': '1', 'name': '', 'sku': '', 'price': 'x'});

      await refresh();

      expect((await db.getItemById('a'))!.name, 'Laptop');
    });
  });

  group('SKU rule', () {
    test(
      'a SKU that differs only by case is rejected, nothing is queued',
      () async {
        await db.addItemWithQueue(newItem('a', sku: 'LAP-1'));

        await expectLater(
          db.addItemWithQueue(newItem('b', sku: 'lap-1')),
          throwsA(isA<ConflictExceptions>()),
        );

        expect((await db.getAllItems()).length, 1);
        expect((await queue.getPendingOp()).length, 1);
      },
    );
  });
}

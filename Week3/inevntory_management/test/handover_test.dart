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

enum Mode { ok, serverError, loseResponse }

class FakeServer {
  Mode mode = Mode.ok;
  final List<Map<String, dynamic>> handovers = [];
  int postCount = 0;

  Future<http.Response> handle(http.Request req) async {
    if (req.method == 'GET') {
      final clientId = req.url.queryParameters['clientId'];
      final found = handovers.where((h) => h['clientId'] == clientId).toList();
      if (found.isEmpty) return http.Response('Not found', 404); 
      return http.Response(jsonEncode(found), 200);
    }

    // POST
    postCount++;
    if (mode == Mode.serverError) {
      return http.Response('boom', 500); 
    }
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    final id = 'srv-${handovers.length + 1}';
    handovers.add({...body, 'id': id}); 
    if (mode == Mode.loseResponse) {
      throw http.ClientException('response lost'); 
    }
    return http.Response(jsonEncode({'id': id}), 201);
  }
}

class Rig {
  final DatabaseService db;
  final SyncQueueService queue;
  final SyncService sync;
  final FakeServer server;
  Rig(this.db, this.queue, this.sync, this.server);
}

Future<Rig> makeRig() async {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);

  final server = FakeServer();
  final api = ApiService(
    HttpClient(client: MockClient(server.handle)),
    baseUrl: 'https://fake.test/api',
  );
  final sync = SyncService(queue: queue, api: api, db: db);

  await db.addItem(
    Item(
      localId: 'item-1',
      remoteId: '10',
      name: 'Laptop',
      price: 1000,
      sku: 'LAP-01',
      stock: 5,
      syncStatus: 'synced',
    ),
  );
  await db.addHandoverWithQueue(
    HandOverModel(
      id: 'handover-1',
      itemLocalId: 'item-1',
      recepientName: 'Ali',
      latitude: 31.5,
      longitude: 74.3,
      acuracymeters: 12,
      signatureBase64: 'abc',
      createdAt: DateTime.parse('2026-12-11T10:00:00.000'),
      remoteId: null,
      lastError: null,
    ),
  );
  return Rig(db, queue, sync, server);
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Retry after failure', () {
    test('failed first, then retry succeeds with no false success', () async {
      final rig = await makeRig();

      rig.server.mode = Mode.serverError;
      await expectLater(
        rig.sync.syncPendingItems(),
        throwsA(isA<ServerException>()),
      );
      var saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'failed');
      expect(saved.lastError, isNotEmpty);
      expect(saved.remoteId, isNull);
      expect(rig.server.handovers, isEmpty);

      rig.server.mode = Mode.ok;
      await rig.sync.syncPendingItems();

      saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'synced');
      expect(saved.remoteId, 'srv-1');
      expect(saved.lastError, isNull);
      expect(await rig.queue.getPendingOp(), isEmpty);
      expect(rig.server.handovers.length, 1);
      await rig.db.close();
    });
  });

  group('Lost response', () {
    test('no duplicate on the server after a lost response', () async {
      final rig = await makeRig();

      rig.server.mode = Mode.loseResponse;
      await expectLater(
        rig.sync.syncPendingItems(),
        throwsA(isA<NetworkException>()),
      );
      expect(rig.server.handovers.length, 1);
      var saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'pending'); 

      rig.server.mode = Mode.ok;
      await rig.sync.syncPendingItems();

      expect(rig.server.postCount, 1);
      expect(rig.server.handovers.length, 1); 
      saved = await rig.db.getHandoverById('handover-1');
      expect(saved!.syncStatus, 'synced');
      expect(saved.remoteId, 'srv-1');
      await rig.db.close();
    });
  });
}
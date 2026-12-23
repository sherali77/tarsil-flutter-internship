import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_helpers.dart';

Future<void> openHandover(TestApp app, {String? remoteId = '7'}) async {
  await app.addItem();
  await app.db.addHandover(
    HandOverModel(
      id: 'h-1',
      itemLocalId: 'item-1',
      recepientName: 'Ali',
      signatureBase64: 'local-signature',
      latitude: null,
      longitude: null,
      acuracymeters: null,
      remoteId: remoteId,
      lastError: null,
    ),
  );
  await app.provider.loadLatesthandover('item-1');
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('loads the server copy and keeps the local one unchanged', () async {
    final app = TestApp(
      serverBody: jsonEncode({
        'id': '7',
        'clientId': 'h-1',
        'recipientName': 'Ali',
        'signatureBase64': 'server-signature',
      }),
    );
    await openHandover(app);

    await app.provider.loadServerHandover();

    expect(app.requests, ['GET /api/handovers/7']);
    expect(app.provider.serverHandover!.signatureBase64, 'server-signature');
    final local = await app.db.getHandoverById('h-1');
    expect(local!.signatureBase64, 'local-signature');
    await app.db.close();
  });

  test('404 shows a clear message', () async {
    final app = TestApp(serverStatus: 404, serverBody: '"Not found"');
    await openHandover(app);

    await app.provider.loadServerHandover();

    expect(app.provider.serverHandover, isNull);
    expect(app.provider.serverHandoverError, 'Handover not found on server');
    await app.db.close();
  });

  test('a handover that is not synced yet sends no request', () async {
    final app = TestApp();
    await openHandover(app, remoteId: null);

    await app.provider.loadServerHandover();

    expect(app.requests, isEmpty);
    expect(
      app.provider.serverHandoverError,
      'This handover is not on the server yet',
    );
    await app.db.close();
  });
}

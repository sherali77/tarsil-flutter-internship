import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/signature_encoder.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/presentation/utils/signature_codec.dart';
import 'package:inevntory_management/presentation/widgets/signature_pad.dart';
import 'package:inevntory_management/presentation/widgets/signature_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('real signature: drawn, encoded, stored, read back, decoded', (
    tester,
  ) async {
    String? stored;

    await tester.runAsync(() async {
      final pad = SignaturePadController();
      pad.startStroke(const Offset(10, 10));
      pad.addPoint(const Offset(100, 80));
      pad.addPoint(const Offset(200, 40));

      // 2) Encode
      final text = await SignatureEncoder().encode(pad.strokeList);
      expect(text.length, lessThan(SignatureEncoder.defaultMaxLength));

      final bytes = decodeSignature(text);
      expect(bytes, isNotNull);
      expect(bytes!.sublist(0, 4), [137, 80, 78, 71]);

      late final DatabaseService db;
      final queue = SyncQueueService(() => db.database);
      db = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);
      await db.addItem(
        Item(
          localId: 'item-1',
          name: 'Laptop',
          price: 1000,
          sku: 'LAP-01',
          stock: 5,
        ),
      );
      await db.addHandoverWithQueue(
        HandOverModel(
          id: 'handover-1',
          itemLocalId: 'item-1',
          recepientName: 'Ali',
          latitude: null,
          longitude: null,
          acuracymeters: null,
          signatureBase64: text,
          remoteId: null,
          lastError: null,
        ),
      );
      final saved = await db.getHandoverById('handover-1');
      stored = saved!.signatureBase64;
      expect(stored, text);
      await db.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SignatureView(base64Text: stored!)),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('No signature'), findsNothing);
  });
}

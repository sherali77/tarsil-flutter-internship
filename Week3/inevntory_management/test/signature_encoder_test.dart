import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/signature_encoder.dart';
import 'package:inevntory_management/presentation/utils/signature_codec.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_helpers.dart';

const strokes = [
  [Offset(20, 20), Offset(120, 90), Offset(200, 40)],
];

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('strokes become a PNG in base64', () async {
    final text = await SignatureEncoder().encode(strokes);

    final bytes = decodeSignature(text)!;
    expect(bytes.take(4), [0x89, 0x50, 0x4E, 0x47]); // PNG header
  });

  test('no strokes is rejected', () async {
    await expectLater(
      SignatureEncoder().encode(const []),
      throwsA(isA<SignatureException>()),
    );
  });

  test('an over-size signature is rejected and nothing is saved', () async {
    final app = TestApp(encoder: SignatureEncoder(maxLength: 10));
    await app.addItem();

    final ok = await app.provider.addHandover(
      itemLocalId: 'item-1',
      recipientName: 'Ali',
      strokes: strokes,
    );

    expect(ok, isFalse);
    expect(app.provider.errormsg, contains('too large'));
    expect(await app.handoverCount(), 0);
    expect(await app.queueCount(), 0);
    await app.db.close();
  });

  test('the same signature is saved when it is under the limit', () async {
    final app = TestApp();
    await app.addItem();

    final ok = await app.provider.addHandover(
      itemLocalId: 'item-1',
      recipientName: 'Ali',
      strokes: strokes,
    );

    expect(ok, isTrue);
    expect(await app.handoverCount(), 1);
    expect(await app.queueCount(), 1);
    await app.db.close();
  });
}

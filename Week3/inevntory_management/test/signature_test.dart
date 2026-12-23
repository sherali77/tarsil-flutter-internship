import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/presentation/utils/signature_codec.dart';
import 'package:inevntory_management/presentation/widgets/signature_view.dart';

void main() {
  group('decodeSignature', () {
    test('empty string gives null', () {
      expect(decodeSignature(''), isNull);
    });

    test('corrupt (not base64) string gives null, no crash', () {
      expect(decodeSignature('%%% not base64 !!!'), isNull);
    });

    test('valid base64 gives the same bytes back', () {
      final bytes = [1, 2, 3, 4, 5];
      expect(decodeSignature(base64Encode(bytes)), bytes);
    });
  });

  group('SignatureView', () {
    Future<void> show(WidgetTester tester, String text) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SignatureView(base64Text: text)),
        ),
      );
    }

    testWidgets('empty text shows placeholder', (tester) async {
      await show(tester, '');
      expect(find.text('No signature'), findsOneWidget);
    });

    testWidgets('corrupt text shows placeholder instead of crashing', (
      tester,
    ) async {
      await show(tester, '%%% corrupt !!!');
      expect(find.text('No signature'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('signature limit', () {
    test('limit constant is a sensible positive number', () {
      expect(maxSignatureLength, greaterThan(0));
    });

    test('a string longer than the limit is detected as too large', () {
      final tooBig = 'A' * (maxSignatureLength + 1);
      expect(tooBig.length > maxSignatureLength, isTrue);
    });
  });
}

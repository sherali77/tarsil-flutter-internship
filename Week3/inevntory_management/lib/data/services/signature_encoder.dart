import 'dart:convert';
import 'dart:ui' as ui;

import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/signature/signature_drawing.dart';

class SignatureEncoder {
  static const int defaultMaxLength = 100000;

  final int maxLength;
  SignatureEncoder({this.maxLength = defaultMaxLength});

  // Strokes -> PNG -> base64. Throws SignatureException if it cannot be used.
  Future<String> encode(List<Stroke> strokes) async {
    if (strokes.isEmpty) {
      throw SignatureException(message: 'Signature is required');
    }

    const size = ui.Size(signatureWidth, signatureHeight);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Offset.zero & size,
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    paintStrokes(canvas, strokes);

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();

    if (data == null) {
      throw SignatureException(
        message: 'Could not read the signature, try again',
      );
    }
    final text = base64Encode(data.buffer.asUint8List());
    if (text.length > maxLength) {
      throw SignatureException(
        message: 'Signature is too large, please sign again smaller',
      );
    }
    return text;
  }
}

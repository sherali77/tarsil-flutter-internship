import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:inevntory_management/presentation/widgets/signature_pad.dart';

const double signatureWidth = 300;
const double signatureHeight = 150;
const int maxSignatureLength = 100000;

Future<String?> encodeSignature(SignaturePadController controller) async {
  const size = Size(signatureWidth, signatureHeight);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

  SignaturePainter(controller).paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();

  if (data == null) return null;
  return base64Encode(data.buffer.asUint8List());
}
Uint8List? decodeSignature(String text) {
  if (text.isEmpty) return null;
  try {
    final bytes = base64Decode(text);
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}
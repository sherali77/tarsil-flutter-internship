import 'package:flutter/painting.dart';

typedef Stroke = List<Offset>;

const double signatureWidth = 300;
const double signatureHeight = 150;

void paintStrokes(Canvas canvas, List<Stroke> strokes) {
  final line = Paint()
    ..color = const Color(0xFF000000)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final dot = Paint()..color = const Color(0xFF000000);

  for (final stroke in strokes) {
    if (stroke.length == 1) {
      canvas.drawCircle(stroke.first, 1.5, dot);
      continue;
    }
    for (int i = 0; i < stroke.length - 1; i++) {
      canvas.drawLine(stroke[i], stroke[i + 1], line);
    }
  }
}

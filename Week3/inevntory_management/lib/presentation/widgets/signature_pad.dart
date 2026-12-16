import 'package:flutter/material.dart';

typedef Stroke = List<Offset>;

class SignaturePadController extends ChangeNotifier {
  final List<Stroke> _strokeList = [];
  List<Stroke> get strokeList => List.unmodifiable(_strokeList);
  bool get isempty => _strokeList.isEmpty;
  void startStroke(Offset point) {
    _strokeList.add([point]);
    notifyListeners();
  }

  void addPoint(Offset point) {
    if (isempty) return;
    _strokeList.last.add(point);
    notifyListeners();
  }

  void clear() {
    _strokeList.clear();
    notifyListeners();
  }
}

class SignaturePainter extends CustomPainter {
  final SignaturePadController controller;
  SignaturePainter(this.controller) : super(repaint: controller);
  @override
  void paint(Canvas canvas, Size size) {
    final strokeList = controller._strokeList;
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokeList) {
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.5, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      for (int i = 0; i < stroke.length - 1; i++) {
        canvas.drawLine(stroke[i], stroke[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(SignaturePainter old) => true;
}

class SignaturePad extends StatelessWidget {
  final SignaturePadController controller;
  final double width;
  final double height;
  const SignaturePad({
    super.key,
    required this.controller,
    this.height = 150,
    this.width = 300,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey),
      ),
      child: ClipRect(
        child: GestureDetector(
          onPanStart: (d) => controller.startStroke(d.localPosition),
          onPanUpdate: (d) => controller.addPoint(d.localPosition),
          child: CustomPaint(
            painter: SignaturePainter(controller),
            size: Size(width, height),
          ),
        ),
      ),
    );
  }
}

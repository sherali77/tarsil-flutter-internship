import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/presentation/widgets/signature_pad.dart';

void main() {
  testWidgets('a dot is recorded', (tester) async {
    final pad = SignaturePadController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SignaturePad(controller: pad)),
        ),
      ),
    );

    await tester.tap(find.byType(SignaturePad));

    expect(pad.strokeList.length, 1);
  });

  testWidgets('a short stroke is recorded from its first point', (
    tester,
  ) async {
    final pad = SignaturePadController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SignaturePad(controller: pad)),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(SignaturePad));
    final finger = await tester.startGesture(center);
    await finger.moveBy(const Offset(0, 10));
    await finger.up();

    final stroke = pad.strokeList.single;
    expect(stroke.length, 2);
    expect(stroke.last - stroke.first, const Offset(0, 10));
  });

  testWidgets('signing up and down does not scroll the page', (tester) async {
    final pad = SignaturePadController();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(height: 300),
                SignaturePad(controller: pad),
                const SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      ),
    );

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(SignaturePad)),
    );
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    await finger.up();

    expect(scroll.offset, 0);
    expect(pad.strokeList.single.length, 7);
  });
}

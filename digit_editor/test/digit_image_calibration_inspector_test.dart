import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('calibration inspector emits validated scale updates',
      (tester) async {
    const initial = LayoutImageCalibration(
      startX: 0,
      startY: 0.5,
      endX: 1,
      endY: 0.5,
      knownDistanceMm: 500,
      sourcePixelWidth: 2000,
      sourcePixelHeight: 1000,
    );
    LayoutImageCalibration? changed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutImageCalibrationInspector(
          value: initial,
          onChanged: (value) => changed = value,
        ),
      ),
    ));

    await tester.enterText(find.widgetWithText(TextFormField, 'Known distance (mm)'), '750');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(changed, isNotNull);
    expect(changed!.knownDistanceMm, 750);
    expect(changed!.millimetresPerPixel, closeTo(0.375, 1e-9));
  });

  testWidgets('physical size inspector emits millimetre dimensions',
      (tester) async {
    Size? changed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutImagePhysicalSizeInspector(
          widthMm: 1200,
          heightMm: 800,
          onChanged: (value) => changed = value,
        ),
      ),
    ));

    await tester.enterText(find.widgetWithText(TextFormField, 'Width (mm)'), '1500.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(changed, const Size(1500.5, 800));
  });
}

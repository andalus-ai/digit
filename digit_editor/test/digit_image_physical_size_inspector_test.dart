import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calibration = LayoutImageCalibration(
    startX: 0,
    startY: 0.5,
    endX: 1,
    endY: 0.5,
    knownDistanceMm: 500,
    sourcePixelWidth: 2000,
    sourcePixelHeight: 1000,
  );

  testWidgets('locked width edit preserves calibrated aspect ratio',
      (tester) async {
    Size? changed;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: LayoutImagePhysicalSizeInspector(
        widthMm: 500,
        heightMm: 250,
        calibration: calibration,
        initiallyLockAspectRatio: true,
        onChanged: (value) => changed = value,
      ),
    )));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Width (mm)'), '800');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(changed, const Size(800, 400));
  });

  testWidgets('use calibrated source size emits physical dimensions',
      (tester) async {
    Size? changed;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: LayoutImagePhysicalSizeInspector(
        widthMm: 100,
        heightMm: 100,
        calibration: calibration,
        onChanged: (value) => changed = value,
      ),
    )));

    await tester.tap(find.text('Use calibrated source size'));
    await tester.pump();
    expect(changed, const Size(500, 250));
  });

  testWidgets('unlocked width edit leaves height unchanged', (tester) async {
    Size? changed;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: LayoutImagePhysicalSizeInspector(
        widthMm: 500,
        heightMm: 250,
        onChanged: (value) => changed = value,
      ),
    )));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Width (mm)'), '700');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(changed, const Size(700, 250));
  });
}

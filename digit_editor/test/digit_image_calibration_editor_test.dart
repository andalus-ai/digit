import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const initial = LayoutImageCalibration(
    startX: 0.2, startY: 0.5, endX: 0.8, endY: 0.5,
    knownDistanceMm: 1200, sourcePixelWidth: 600, sourcePixelHeight: 400,
  );

  testWidgets('dragging marker previews and commits once', (tester) async {
    final previews = <LayoutImageCalibration>[];
    final commits = <LayoutImageCalibration>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      LayoutImageCalibrationEditor(
        value: initial, sourceSize: const Size(600, 400),
        onPreviewChanged: previews.add, onCommitted: commits.add,
      ),
    )));
    await tester.drag(find.bySemanticsLabel(
      'A calibration point. Drag to reposition.'), const Offset(30, 20));
    await tester.pump();
    expect(previews, isNotEmpty);
    expect(commits, hasLength(1));
    expect(commits.single.startX, closeTo(0.25, 0.001));
    expect(commits.single.startY, closeTo(0.55, 0.001));
    expect(commits.single.endX, initial.endX);
  });

  testWidgets('disabled editor does not commit movement', (tester) async {
    var commits = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      LayoutImageCalibrationEditor(
        value: initial, sourceSize: const Size(600, 400), enabled: false,
        onPreviewChanged: (_) {}, onCommitted: (_) => commits++,
      ),
    )));
    await tester.drag(find.bySemanticsLabel(
      'B calibration point. Drag to reposition.'), const Offset(40, 0));
    await tester.pump();
    expect(commits, 0);
  });

  testWidgets('invalid source dimensions show safe message', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      LayoutImageCalibrationEditor(
        value: initial, sourceSize: Size.zero,
        onPreviewChanged: (_) {}, onCommitted: (_) {},
      ),
    )));
    expect(find.text('A valid source image size is required.'), findsOneWidget);
  });
}
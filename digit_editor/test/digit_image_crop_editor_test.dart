import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('aspect preset emits normalized crop preview and one commit',
      (tester) async {
    LayoutNormalizedCrop? preview;
    LayoutNormalizedCrop? committed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutImageCropEditor(
          crop: const LayoutNormalizedCrop(),
          sourceSize: const Size(400, 300),
          onPreviewChanged: (value) => preview = value,
          onCommitted: (value) => committed = value,
        ),
      ),
    ));

    await tester.tap(find.widgetWithText(ChoiceChip, '1:1'));
    await tester.pump();

    expect(preview, isNotNull);
    expect(committed, isNotNull);
    expect(committed!.width / committed!.height, closeTo(0.75, 0.001));
    expect(committed!.left, greaterThanOrEqualTo(0));
    expect(committed!.top, greaterThanOrEqualTo(0));
    expect(committed!.left + committed!.width, lessThanOrEqualTo(1));
    expect(committed!.top + committed!.height, lessThanOrEqualTo(1));
  });

  testWidgets('disabled crop editor does not change crop', (tester) async {
    var commits = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutImageCropEditor(
          crop: const LayoutNormalizedCrop(),
          sourceSize: const Size(400, 300),
          enabled: false,
          onPreviewChanged: (_) {},
          onCommitted: (_) => commits++,
        ),
      ),
    ));

    await tester.tap(find.widgetWithText(ChoiceChip, '4:3'));
    await tester.pump();
    expect(commits, 0);
  });
}

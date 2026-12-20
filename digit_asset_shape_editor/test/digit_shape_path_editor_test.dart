import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutShapeDefinition shape() => LayoutShapeDefinition(
  reference: const LayoutMetadataAssetReference(assetId: 'shape', version: 1),
  displayName: 'Test shape',
  commands: const [
    LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0.5, y1: 0.5),
    LayoutPathCommand(operation: LayoutPathOperation.cubicTo,
      x1: 0.2, y1: 0.2, x2: 0.8, y2: 0.2, x3: 0.8, y3: 0.8),
    LayoutPathCommand(operation: LayoutPathOperation.close),
  ],
);

void main() {
  testWidgets('dragging an anchor emits transient draft and one end commit', (tester) async {
    var changed = 0;
    var ended = 0;
    LayoutShapeDefinition? latest;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 200,
          height: 200,
          child: LayoutShapePathEditor(
            definition: shape(),
            onChanged: (value) { changed++; latest = value; },
            onChangeEnd: (value) { ended++; latest = value; },
          ),
        ),
      ),
    ));
    await tester.drag(find.byType(LayoutShapePathEditor), const Offset(20, 20),
      warnIfMissed: false);
    await tester.pump();
    expect(changed, greaterThan(0));
    expect(ended, 1);
    expect(latest!.commands.first.x1, closeTo(0.6, 0.01));
    expect(latest!.commands.first.y1, closeTo(0.6, 0.01));
  });

  testWidgets('grid snapping keeps edited points normalized', (tester) async {
    LayoutShapeDefinition? latest;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 200,
          height: 200,
          child: LayoutShapePathEditor(
            definition: shape(),
            gridDivisions: 10,
            onChanged: (value) => latest = value,
            onChangeEnd: (_) {},
          ),
        ),
      ),
    ));
    await tester.drag(find.byType(LayoutShapePathEditor), const Offset(13, 17),
      warnIfMissed: false);
    await tester.pump();
    expect(latest, isNotNull);
    expect((latest!.commands.first.x1! * 10).roundToDouble(),
      closeTo(latest!.commands.first.x1! * 10, 0.001));
    expect(latest!.commands.first.x1, inInclusiveRange(0, 1));
    expect(latest!.commands.first.y1, inInclusiveRange(0, 1));
  });
}

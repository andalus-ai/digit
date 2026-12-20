import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutShapeDefinition sampleShape() => LayoutShapeDefinition(
  reference: const LayoutAssetReference(assetId: 'chair', version: 1),
  displayName: 'Chair',
  commands: const [
    LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0.1, y1: 0.1),
    LayoutPathCommand(operation: LayoutPathOperation.quadraticTo, x1: 0.2, y1: 0.3, x2: 0.8, y2: 0.9),
    LayoutPathCommand(operation: LayoutPathOperation.cubicTo, x1: 0.1, y1: 0.2, x2: 0.3, y2: 0.4, x3: 0.9, y3: 0.8),
    LayoutPathCommand(operation: LayoutPathOperation.close),
  ],
);

void main() {
  test('moves path anchors and preserves source definition', () {
    final source = sampleShape();
    final edited = LayoutShapePathEditing.movePoint(
      source, commandIndex: 1, point: LayoutShapePointKind.anchor, x: 0.7, y: 0.6,
    );
    expect(source.commands[1].x2, 0.8);
    expect(edited.commands[1].x2, 0.7);
    expect(edited.commands[1].y2, 0.6);
    expect(edited.reference.version, 1);
  });

  test('moves cubic control points without changing other points', () {
    final edited = LayoutShapePathEditing.movePoint(
      sampleShape(), commandIndex: 2, point: LayoutShapePointKind.control2, x: 0.5, y: 0.6,
    );
    expect(edited.commands[2].x1, 0.1);
    expect(edited.commands[2].x2, 0.5);
    expect(edited.commands[2].y2, 0.6);
    expect(edited.commands[2].x3, 0.9);
  });

  test('rejects unsupported points and out-of-range coordinates', () {
    expect(() => LayoutShapePathEditing.movePoint(
      sampleShape(), commandIndex: 3, point: LayoutShapePointKind.anchor, x: 0.5, y: 0.5,
    ), throwsArgumentError);
    expect(() => LayoutShapePathEditing.movePoint(
      sampleShape(), commandIndex: 0, point: LayoutShapePointKind.anchor, x: 1.1, y: 0.5,
    ), throwsArgumentError);
  });

  testWidgets('inspector emits immutable per-placement properties', (tester) async {
    final node = LayoutNode(
      id: 'node-1',
      kind: layoutShapeAssetNodeKind,
      geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 80),
    );
    LayoutNode? updated;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LayoutShapeInspector(node: node, onNodeChanged: (value) => updated = value)),
    ));
    await tester.drag(find.byType(Slider).first, const Offset(30, 0));
    await tester.pump();
    expect(updated, isNotNull);
    expect(updated!.properties[layoutShapeStrokeWidthProperty], isA<double>());
    expect(node.properties, isEmpty);
  });
}

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('captures selected composite part and commits one immutable draft', () {
    const chair = LayoutMetadataAssetReference(assetId: 'chair', version: 2);
    final composite = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'set', version: 1),
      displayName: 'Set',
      parts: const [
        LayoutShapePart(
          partId: 'part-chair',
          shape: chair, left: 0.2, top: 0.2, width: 0.3, height: 0.3,
        ),
      ],
    );
    final catalog = LayoutShapeCatalogSnapshot(shapes: [
      LayoutPathShapeAsset(LayoutShapeDefinition(
        reference: chair,
        displayName: 'Chair',
        commands: const [
          LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
          LayoutPathCommand(operation: LayoutPathOperation.close),
        ],
      )),
      LayoutCompositeShapeAsset(composite),
    ]);
    final document = LayoutDocument(id: 'floor', nodes: [
      LayoutNode(
        id: 'set-node',
        kind: layoutShapeAssetNodeKind,
        geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 100),
        properties: const {
          layoutShapeAssetIdProperty: 'set',
          layoutShapeAssetVersionProperty: 1,
        },
      ),
    ]);
    LayoutCompositeShapeDefinition? preview;
    LayoutCompositeShapeDefinition? committed;
    String? selectedPartId;
    final interaction = LayoutCompositePartCanvasInteraction(
      catalog: catalog,
      onPreviewChanged: (value) => preview = value,
      onCommitted: (value) => committed = value,
      onSelectedPartIdChanged: (value) => selectedPartId = value,
    );

    expect(interaction.start(
      document, ['set-node'], const LayoutPoint(35, 35),
    ), isTrue);
    expect(selectedPartId, 'part-chair');
    interaction.update(const LayoutPoint(45, 45));
    expect(preview!.parts.single.left, closeTo(0.3, 1e-10));
    interaction.finish();
    expect(committed!.parts.single.top, closeTo(0.3, 1e-10));
    expect(committed!.parts.single.shape, chair);
    expect(interaction.isActive, isFalse);
  });
}

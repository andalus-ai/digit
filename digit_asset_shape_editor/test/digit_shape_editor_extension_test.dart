import 'dart:ui' as ui;

import 'package:alhambra_digit_core/digit_core.dart'
    show LayoutNode, LayoutRect, LayoutMetadataAssetReference;
import 'package:alhambra_digit_asset_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutPathShapeAsset pathShape(String id, int version) => LayoutPathShapeAsset(
  LayoutShapeDefinition(
    reference: LayoutMetadataAssetReference(assetId: id, version: version),
    displayName: id,
    commands: const [
      LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0.5, y1: 0),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 0, y1: 1),
      LayoutPathCommand(operation: LayoutPathOperation.close),
    ],
  ),
);

LayoutCompositeShapeAsset composite() => LayoutCompositeShapeAsset(
  LayoutCompositeShapeDefinition(
    reference: const LayoutAssetReference(assetId: 'chair-set', version: 1),
    displayName: 'Chair set',
    parts: const [
      LayoutShapePart(
        partId: 'part-chair-a',
        shape: LayoutAssetReference(assetId: 'chair', version: 1),
        left: 0, top: 0, width: 0.5, height: 0.5,
      ),
      LayoutShapePart(
        partId: 'part-chair-b',
        shape: LayoutAssetReference(assetId: 'chair', version: 1),
        left: 0.5, top: 0.5, width: 0.5, height: 0.5,
        rotationDegrees: 90,
      ),
    ],
  ),
);

void main() {
  test('exposes exact-version palette items and creates canonical nodes', () {
    final extension = LayoutShapeEditorExtension(
      catalog: LayoutShapeCatalogSnapshot(shapes: [pathShape('chair', 2)]),
    );
    final item = extension.paletteItems.single;
    expect(item.reference.version, 2);
    final node = item.createNode(
      nodeId: 'node-1',
      geometry: const LayoutRect(left: 10, top: 20, width: 100, height: 80),
    );
    expect(node.kind, layoutShapeAssetNodeKind);
    expect(node.kindVersion, 1);
    expect(node.properties[layoutShapeAssetIdProperty], 'chair');
    expect(node.properties[layoutShapeAssetVersionProperty], 2);
    expect(node.domainEntityId, isNull);
  });

  test('registers the shape renderer alongside other extension renderers', () {
    final extension = LayoutShapeEditorExtension(
      catalog: LayoutShapeCatalogSnapshot(shapes: [pathShape('chair', 1)]),
    );
    final registry = extension.createRegistry();
    expect(registry.rendererFor(layoutShapeAssetNodeKind), isNotNull);
    expect(registry.kinds, contains(layoutShapeAssetNodeKind));
  });

  test('paints a path and a composite through the shared renderer contract', () {
    final extension = LayoutShapeEditorExtension(
      catalog: LayoutShapeCatalogSnapshot(
        shapes: [pathShape('chair', 1), composite()],
      ),
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final renderer = extension.createRegistry()
        .rendererFor(layoutShapeAssetNodeKind)!;
    for (final item in extension.paletteItems) {
      final node = item.createNode(
        nodeId: 'node-${item.reference.assetId}',
        geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 100),
      );
      renderer.paint(
        canvas, const ui.Rect.fromLTWH(0, 0, 100, 100), node, false, 1,
      );
    }
    expect(recorder.endRecording(), isA<ui.Picture>());
  });

  test('draws a visible placeholder for unresolved exact versions', () {
    final extension = LayoutShapeEditorExtension(
      catalog: LayoutShapeCatalogSnapshot(shapes: [pathShape('chair', 1)]),
    );
    final staleNode = LayoutNode(
      id: 'node-stale',
      kind: layoutShapeAssetNodeKind,
      geometry: const LayoutRect(left: 0, top: 0, width: 40, height: 40),
      properties: {
        layoutShapeAssetIdProperty: 'chair',
        layoutShapeAssetVersionProperty: 2,
      },
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    extension.createRegistry().rendererFor(layoutShapeAssetNodeKind)!.paint(
      canvas, const ui.Rect.fromLTWH(0, 0, 40, 40), staleNode, false, 1,
    );
    expect(recorder.endRecording(), isA<ui.Picture>());
  });

  test('rejects duplicate renderer kind registration', () {
    final extension = LayoutShapeEditorExtension(
      catalog: LayoutShapeCatalogSnapshot(shapes: [pathShape('chair', 1)]),
    );
    expect(() => extension.createRegistry(additionalRenderers: [
      LayoutComponentRenderer(
        kind: layoutShapeAssetNodeKind,
        paint: (_, __, ___, ____, _____) {},
      ),
    ]), throwsArgumentError);
  });
}

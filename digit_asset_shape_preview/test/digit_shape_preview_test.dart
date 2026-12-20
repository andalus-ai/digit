import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_digit_asset_processing/digit_asset_processing.dart';
import 'package:alhambra_digit_asset_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_preview/digit_asset_shape_preview.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

LayoutPathShapeAsset pathShape(String id, int version) => LayoutPathShapeAsset(
  LayoutShapeDefinition(
    reference: LayoutAssetReference(assetId: id, version: version),
    displayName: id,
    commands: const [
      LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0.1, y1: 0.1),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 0.9, y1: 0.1),
      LayoutPathCommand(operation: LayoutPathOperation.quadraticTo, x1: 0.9, y1: 0.9, x2: 0.1, y2: 0.9),
      LayoutPathCommand(operation: LayoutPathOperation.cubicTo, x1: 0.1, y1: 0.7, x2: 0.3, y2: 0.1, x3: 0.1, y3: 0.1),
      LayoutPathCommand(operation: LayoutPathOperation.close),
    ],
  ),
);

LayoutCompositeShapeAsset composite() => LayoutCompositeShapeAsset(
  LayoutCompositeShapeDefinition(
    reference: const LayoutAssetReference(assetId: 'chair-group', version: 1),
    displayName: 'Chair group',
    parts: const [
      LayoutShapePart(
        shape: LayoutAssetReference(assetId: 'chair', version: 1),
        left: 0, top: 0, width: 0.5, height: 0.5,
      ),
      LayoutShapePart(
        shape: LayoutAssetReference(assetId: 'chair', version: 1),
        left: 0.5, top: 0.5, width: 0.5, height: 0.5,
        rotationDegrees: 90,
      ),
    ],
  ),
);

LayoutAssetProcessingProfile profile({int maxDimension = 256, int maxOutputBytes = 1024 * 1024}) =>
  LayoutAssetProcessingProfile(
    id: 'shape-preview-v1',
    version: 1,
    purposes: {LayoutAssetProcessingPurpose.shapePreview},
    maxDimension: maxDimension,
    maxOutputBytes: maxOutputBytes,
  );

void main() {
  test('renders normalized path curves into a bounded PNG', () {
    final shape = pathShape('chair', 1);
    final catalog = LayoutShapeCatalogSnapshot(shapes: [shape]);
    final bytes = const LayoutShapePreviewRenderer().render(
      shape: shape,
      catalog: catalog,
      size: 128,
    );
    final decoded = img.decodeImage(bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, 128);
    expect(decoded.height, 128);
  });

  test('rejects unbounded canvas and curve settings', () {
    final shape = pathShape('chair', 1);
    final catalog = LayoutShapeCatalogSnapshot(shapes: [shape]);
    expect(() => const LayoutShapePreviewRenderer().render(
      shape: shape, catalog: catalog, size: 5000,
    ), throwsArgumentError);
    expect(() => const LayoutShapePreviewRenderer(curveSegments: 100).render(
      shape: shape, catalog: catalog,
    ), throwsArgumentError);
  });

  test('renders composite shape parts with exact version references', () {
    final chair = pathShape('chair', 1);
    final group = composite();
    final catalog = LayoutShapeCatalogSnapshot(shapes: [chair, group]);
    final bytes = const LayoutShapePreviewRenderer().render(
      shape: group,
      catalog: catalog,
      size: 160,
    );
    expect(img.decodeImage(bytes)!.width, 160);
  });

  test('processor publishes a PNG rendition pinned to exact shape version', () async {
    final shape = pathShape('chair', 1);
    final input = Uint8List.fromList(utf8.encode(LayoutShapeAssetCodec.encode(shape)));
    List<LayoutShapePreviewPayload>? published;
    final processor = LayoutShapePreviewProcessor(
      readSource: (_) async => input,
      resolveCatalog: (root) async => LayoutShapeCatalogSnapshot(shapes: [root]),
      publishRenditions: (items) async => published = items,
      sha256: (_) async => digest,
      createRenditionId: () => 'preview-1',
      clock: () => DateTime.utc(2026),
    );
    final outputs = await processor.process(
      source: const LayoutAssetVersionRef(assetId: 'chair', version: 1),
      profile: profile(),
      isCancellationRequested: () => false,
    );
    expect(outputs, hasLength(1));
    expect(outputs.single.source.version, 1);
    expect(outputs.single.purpose, LayoutAssetProcessingPurpose.shapePreview);
    expect(outputs.single.width, 256);
    expect(published, hasLength(1));
    expect(img.decodeImage(published!.single.bytes)!.height, 256);
  });

  test('requires catalog to contain exact root and all composite dependencies', () async {
    final shape = composite();
    final input = Uint8List.fromList(utf8.encode(LayoutShapeAssetCodec.encode(shape)));
    final processor = LayoutShapePreviewProcessor(
      readSource: (_) async => input,
      resolveCatalog: (_) async => LayoutShapeCatalogSnapshot(shapes: [shape]),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'missing-child',
    );
    await expectLater(processor.process(
      source: const LayoutAssetVersionRef(assetId: 'chair-group', version: 1),
      profile: profile(),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
  });

  test('rejects preview profiles below minimum render dimension', () async {
    final shape = pathShape('chair', 1);
    final input = Uint8List.fromList(utf8.encode(LayoutShapeAssetCodec.encode(shape)));
    final processor = LayoutShapePreviewProcessor(
      readSource: (_) async => input,
      resolveCatalog: (root) async => LayoutShapeCatalogSnapshot(shapes: [root]),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'too-small',
    );
    await expectLater(processor.process(
      source: const LayoutAssetVersionRef(assetId: 'chair', version: 1),
      profile: profile(maxDimension: 32),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
  });

  test('cancellation and output limits prevent publication', () async {
    final shape = pathShape('chair', 1);
    final input = Uint8List.fromList(utf8.encode(LayoutShapeAssetCodec.encode(shape)));
    var writes = 0;
    final processor = LayoutShapePreviewProcessor(
      readSource: (_) async => input,
      resolveCatalog: (root) async => LayoutShapeCatalogSnapshot(shapes: [root]),
      publishRenditions: (_) async => writes++,
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
    );
    expect(await processor.process(
      source: const LayoutAssetVersionRef(assetId: 'chair', version: 1),
      profile: profile(),
      isCancellationRequested: () => true,
    ), isEmpty);
    await expectLater(processor.process(
      source: const LayoutAssetVersionRef(assetId: 'chair', version: 1),
      profile: profile(maxOutputBytes: 1),
      isCancellationRequested: () => false,
    ), throwsFormatException);
    expect(writes, 0);
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_digit_asset_processing/digit_asset_processing.dart';
import 'package:alhambra_digit_asset_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

LayoutPathShapeAsset pathShape(String id, int version) => LayoutPathShapeAsset(
  LayoutShapeDefinition(
    reference: LayoutAssetReference(assetId: id, version: version),
    displayName: id,
    commands: const [
      LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0, y1: 0),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 0),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
      LayoutPathCommand(operation: LayoutPathOperation.close),
    ],
  ),
);

LayoutCompositeShapeAsset composite(String id, int version, String child, int childVersion) =>
    LayoutCompositeShapeAsset(
      LayoutCompositeShapeDefinition(
        reference: LayoutAssetReference(assetId: id, version: version),
        displayName: id,
        parts: [
          LayoutShapePart(
            partId: 'part-$id',
            shape: LayoutAssetReference(assetId: child, version: childVersion),
            left: 0, top: 0, width: 1, height: 1,
          ),
        ],
      ),
    );

LayoutAssetProcessingProfile profile() => const LayoutAssetProcessingProfile(
  id: 'shape-normalize-v1',
  version: 1,
  purposes: {LayoutAssetProcessingPurpose.custom},
  maxOutputBytes: 1024 * 1024,
);

void main() {
  test('round-trips path shape through versioned canonical codec', () {
    final original = pathShape('chair-outline', 2);
    final encoded = LayoutShapeAssetCodec.encode(original);
    final decoded = LayoutShapeAssetCodec.decode(encoded) as LayoutPathShapeAsset;
    expect(decoded.reference.assetId, 'chair-outline');
    expect(decoded.reference.version, 2);
    expect(decoded.definition.commands, hasLength(4));
    expect(LayoutShapeAssetCodec.encode(decoded), encoded);
  });

  test('round-trips composite shape and normalized transforms', () {
    final original = composite('chair-set', 1, 'chair-outline', 2);
    final decoded = LayoutShapeAssetCodec.decode(
      LayoutShapeAssetCodec.encode(original),
    ) as LayoutCompositeShapeAsset;
    expect(decoded.definition.parts.single.shape.version, 2);
    expect(decoded.definition.parts.single.width, 1);
    expect(decoded.definition.parts.single.partId, isNotEmpty);
    expect(jsonDecode(LayoutShapeAssetCodec.encode(decoded))['schemaVersion'], 2);
  });


  test('migrates v1 composite parts to deterministic stable IDs', () {
    final legacy = jsonEncode({
      'schema': 'alhambra.layout.shape',
      'schemaVersion': 1,
      'kind': 'composite',
      'reference': {'assetId': 'legacy-set', 'version': 3},
      'displayName': 'Legacy set',
      'parts': [
        {
          'shape': {'assetId': 'chair', 'version': 2},
          'left': 0, 'top': 0, 'width': 0.4, 'height': 0.4,
        },
        {
          'shape': {'assetId': 'table', 'version': 5},
          'left': 0.5, 'top': 0.5, 'width': 0.4, 'height': 0.4,
        },
      ],
    });
    final first = (LayoutShapeAssetCodec.decode(legacy) as LayoutCompositeShapeAsset)
        .definition;
    final second = (LayoutShapeAssetCodec.decode(legacy) as LayoutCompositeShapeAsset)
        .definition;
    expect(first.parts.map((part) => part.partId).toList(),
        ['legacy:legacy-set@3:0', 'legacy:legacy-set@3:1']);
    expect(first.parts.map((part) => part.partId),
        second.parts.map((part) => part.partId));
    final canonical = LayoutShapeAssetCodec.encode(
      LayoutCompositeShapeAsset(first),
    );
    final decoded = (LayoutShapeAssetCodec.decode(canonical)
        as LayoutCompositeShapeAsset).definition;
    expect(decoded.parts.map((part) => part.partId),
        first.parts.map((part) => part.partId));
    final reordered = LayoutCompositeShapeDefinition(
      reference: decoded.reference,
      displayName: decoded.displayName,
      parts: decoded.parts.reversed,
    );
    final reorderedRoundTrip = (LayoutShapeAssetCodec.decode(
      LayoutShapeAssetCodec.encode(LayoutCompositeShapeAsset(reordered)),
    ) as LayoutCompositeShapeAsset).definition;
    expect(
      reorderedRoundTrip.parts.map((part) => part.partId).toList(),
      first.parts.map((part) => part.partId).toList().reversed.toList(),
    );
  });

  test('encoding requires explicit stable IDs for every composite part', () {
    final unnormalized = LayoutCompositeShapeDefinition(
      reference: const LayoutAssetReference(assetId: 'draft-set', version: 1),
      displayName: 'Draft set',
      parts: const [
        LayoutShapePart(
          shape: LayoutAssetReference(assetId: 'chair', version: 1),
          left: 0, top: 0, width: 1, height: 1,
        ),
      ],
    );
    expect(
      () => LayoutShapeAssetCodec.encode(
        LayoutCompositeShapeAsset(unnormalized),
      ),
      throwsArgumentError,
    );

    final normalized = unnormalized.withStablePartIds(
      idFactory: (index, part) => 'host-part-$index',
    );
    final encoded = jsonDecode(LayoutShapeAssetCodec.encode(
      LayoutCompositeShapeAsset(normalized),
    )) as Map<String, Object?>;
    expect((encoded['parts'] as List).single['partId'], 'host-part-0');
  });

  test('v2 composite codec rejects missing or duplicate part IDs', () {
    final root = {
      'schema': 'alhambra.layout.shape',
      'schemaVersion': 2,
      'kind': 'composite',
      'reference': {'assetId': 'stable-set', 'version': 1},
      'displayName': 'Stable set',
      'parts': [
        {
          'partId': 'same',
          'shape': {'assetId': 'chair', 'version': 1},
          'left': 0, 'top': 0, 'width': 0.4, 'height': 0.4,
        },
        {
          'partId': 'same',
          'shape': {'assetId': 'table', 'version': 1},
          'left': 0.5, 'top': 0.5, 'width': 0.4, 'height': 0.4,
        },
      ],
    };
    expect(() => LayoutShapeAssetCodec.decode(jsonEncode(root)),
        throwsArgumentError);
    final missing = Map<String, Object?>.from(root);
    missing['parts'] = [
      {
        'shape': {'assetId': 'chair', 'version': 1},
        'left': 0, 'top': 0, 'width': 1, 'height': 1,
      },
    ];
    expect(() => LayoutShapeAssetCodec.decode(jsonEncode(missing)),
        throwsFormatException);
  });

  test('rejects invalid path coordinates and malformed schema', () {
    expect(() => LayoutShapeDefinition(
      reference: const LayoutAssetReference(assetId: 'bad', version: 1),
      displayName: 'Bad',
      commands: const [
        LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: -1, y1: 0),
      ],
    ).validated(), throwsArgumentError);
    expect(() => LayoutShapeAssetCodec.decode('{"schema":"wrong","schemaVersion":1}'),
      throwsFormatException);
  });

  test('catalog validates version-pinned dependencies and rejects missing refs/cycles', () {
    final base = pathShape('base', 1);
    final group = composite('group', 1, 'base', 1);
    expect(LayoutShapeCatalogSnapshot(shapes: [base, group]).shapes, hasLength(2));
    expect(() => LayoutShapeCatalogSnapshot(shapes: [composite('orphan', 1, 'missing', 1)]),
      throwsArgumentError);
    final a = composite('a', 1, 'b', 1);
    final b = composite('b', 1, 'a', 1);
    expect(() => LayoutShapeCatalogSnapshot(shapes: [a, b]), throwsArgumentError);
    final duplicate = pathShape('duplicate', 1);
    expect(() => LayoutShapeCatalogSnapshot(shapes: [duplicate, duplicate]), throwsArgumentError);
    final nested = [
      composite('level-1', 1, 'level-2', 1),
      composite('level-2', 1, 'level-3', 1),
      pathShape('level-3', 1),
    ];
    expect(() => LayoutShapeCatalogSnapshot(
      shapes: nested,
      limits: const LayoutShapeCatalogLimits(maxDependencyDepth: 2),
    ), throwsArgumentError);
  });


  test('published composite catalog rejects parts without stable IDs', () {
    final unnormalized = LayoutCompositeShapeAsset(
      LayoutCompositeShapeDefinition(
        reference: const LayoutAssetReference(assetId: 'unnormalized', version: 1),
        displayName: 'Unnormalized',
        parts: const [
          LayoutShapePart(
            shape: LayoutAssetReference(assetId: 'chair', version: 1),
            left: 0, top: 0, width: 1, height: 1,
          ),
        ],
      ),
    );
    expect(() => LayoutShapeCatalogSnapshot(shapes: [unnormalized]),
        throwsArgumentError);
  });

  test('published catalog rejects blank and duplicate composite part IDs', () {
    LayoutCompositeShapeAsset withParts(List<LayoutShapePart> parts) =>
        LayoutCompositeShapeAsset(LayoutCompositeShapeDefinition(
          reference: const LayoutAssetReference(assetId: 'catalog-composite', version: 1),
          displayName: 'Catalog composite',
          parts: parts,
        ));
    final validPart = composite('valid', 1, 'child', 1).definition.parts.single;
    final blank = LayoutShapePart(
      partId: '  ', shape: validPart.shape, left: 0, top: 0,
      width: 1, height: 1,
    );
    expect(() => LayoutShapeCatalogSnapshot(shapes: [withParts([blank])]),
        throwsArgumentError);
    final duplicateA = LayoutShapePart(
      partId: 'duplicate', shape: validPart.shape, left: 0, top: 0,
      width: 0.4, height: 0.4,
    );
    final duplicateB = LayoutShapePart(
      partId: 'duplicate', shape: validPart.shape, left: 0.5, top: 0.5,
      width: 0.4, height: 0.4,
    );
    expect(() => LayoutShapeCatalogSnapshot(
      shapes: [withParts([duplicateA, duplicateB]), pathShape('child', 1)],
    ), throwsArgumentError);
  });

  test('catalog enforces command, part and dependency depth budgets', () {
    expect(() => LayoutShapeCatalogSnapshot(
      shapes: [pathShape('base', 1)],
      limits: const LayoutShapeCatalogLimits(maxCommandsPerShape: 2),
    ), throwsArgumentError);
    expect(() => LayoutShapeCatalogSnapshot(
      shapes: [composite('c', 1, 'base', 1), pathShape('base', 1)],
      limits: const LayoutShapeCatalogLimits(maxPartsPerComposite: 0),
    ), throwsArgumentError);
  });

  test('processor validates exact source pin and atomically publishes canonical JSON', () async {
    final source = const LayoutAssetVersionRef(assetId: 'chair-outline', version: 2);
    final bytes = utf8.encode(LayoutShapeAssetCodec.encode(pathShape('chair-outline', 2)));
    List<LayoutShapeRenditionPayload>? published;
    final processor = LayoutShapeAssetProcessor(
      readSource: (_) async => Uint8List.fromList(bytes),
      publishRenditions: (items) async => published = items,
      sha256: (_) async => digest,
      createRenditionId: () => 'shape-rendition-1',
      clock: () => DateTime.utc(2026, 1, 1),
    );
    final outputs = await processor.process(
      source: source,
      profile: profile(),
      isCancellationRequested: () => false,
    );
    expect(outputs, hasLength(1));
    expect(outputs.single.source.version, 2);
    expect(outputs.single.mimeType, 'application/vnd.alhambra.layout-shape+json');
    expect(published, hasLength(1));
    expect(LayoutShapeAssetCodec.decode(utf8.decode(published!.single.bytes)),
      isA<LayoutPathShapeAsset>());
  });

  test('processor rejects mismatched source identity and respects cancellation', () async {
    final bytes = utf8.encode(LayoutShapeAssetCodec.encode(pathShape('different', 2)));
    var publishCount = 0;
    final processor = LayoutShapeAssetProcessor(
      readSource: (_) async => Uint8List.fromList(bytes),
      publishRenditions: (_) async => publishCount++,
      sha256: (_) async => digest,
      createRenditionId: () => 'mismatch',
    );
    await expectLater(processor.process(
      source: const LayoutAssetVersionRef(assetId: 'expected', version: 2),
      profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);
    final cancelled = LayoutShapeAssetProcessor(
      readSource: (_) async => Uint8List.fromList(bytes),
      publishRenditions: (_) async => publishCount++,
      sha256: (_) async => digest,
      createRenditionId: () => 'cancelled',
    );
    expect(await cancelled.process(
      source: const LayoutAssetVersionRef(assetId: 'different', version: 2),
      profile: profile(),
      isCancellationRequested: () => true,
    ), isEmpty);
    expect(publishCount, 0);
  });
}

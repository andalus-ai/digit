import 'package:alhambra_digit_core/digit_core.dart' show LayoutMetadataAssetReference;
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutCompositeShapeDefinition fixture() => LayoutCompositeShapeDefinition(
  reference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 4),
  displayName: 'Table set',
  parts: const [
    LayoutShapePart(partId: 'part-chair-a', shape: LayoutMetadataAssetReference(assetId: 'chair', version: 2),
      left: 0.1, top: 0.1, width: 0.2, height: 0.2),
    LayoutShapePart(partId: 'part-chair-b', shape: LayoutMetadataAssetReference(assetId: 'chair', version: 2),
      left: 0.4, top: 0.2, width: 0.2, height: 0.2),
    LayoutShapePart(partId: 'part-table', shape: LayoutMetadataAssetReference(assetId: 'table', version: 7),
      left: 0.7, top: 0.3, width: 0.2, height: 0.2),
  ],
);

void main() {
  test('updates transforms immutably and preserves exact child references', () {
    final source = fixture();
    final changed = LayoutCompositeShapeEditing.updatePart(
      source, partIndex: 1, left: 0.45, rotationDegrees: 30,
    );
    expect(source.parts[1].left, 0.4);
    expect(changed.parts[1].left, 0.45);
    expect(changed.parts[1].rotationDegrees, 30);
    expect(changed.parts[1].shape.assetId, 'chair');
    expect(changed.parts[1].shape.version, 2);
  });

  test('requires explicit normalization instead of inventing positional IDs', () {
    final legacy = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'legacy-set', version: 2),
      displayName: 'Legacy set',
      parts: const [
        LayoutShapePart(
          shape: LayoutMetadataAssetReference(assetId: 'chair', version: 1),
          left: 0, top: 0, width: 0.4, height: 0.4,
        ),
        LayoutShapePart(
          shape: LayoutMetadataAssetReference(assetId: 'table', version: 1),
          left: 0.5, top: 0.5, width: 0.4, height: 0.4,
        ),
      ],
    );

    expect(
      () => LayoutCompositeShapeEditing.updatePart(
        legacy, partIndex: 0, left: 0.1,
      ),
      throwsStateError,
    );

    final normalized = legacy.withStablePartIds(
      idFactory: (index, part) => 'host-part-$index',
    );
    final moved = LayoutCompositeShapeEditing.updatePart(
      normalized, partIndex: 0, left: 0.1,
    );
    expect(moved.parts.map((part) => part.partId).toList(),
        ['host-part-0', 'host-part-1']);
  });

  test('duplicates and removes parts without changing source definition', () {
    final source = fixture();
    final duplicated = LayoutCompositeShapeEditing.duplicatePart(source, partIndex: 0, newPartId: 'part-chair-copy');
    expect(source.parts, hasLength(3));
    expect(duplicated.parts, hasLength(4));
    expect(duplicated.parts.last.shape.version, 2);
    final removed = LayoutCompositeShapeEditing.removePart(duplicated, partIndex: 3);
    expect(removed.parts, hasLength(3));
  });

  test('prevents removing the final part and out-of-bounds edits', () {
    final source = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'single', version: 1),
      displayName: 'Single',
      parts: const [LayoutShapePart(
        shape: LayoutMetadataAssetReference(assetId: 'chair', version: 1),
        left: 0, top: 0, width: 1, height: 1,
      )],
    );
    expect(() => LayoutCompositeShapeEditing.removePart(source, partIndex: 0),
        throwsStateError);
    expect(() => LayoutCompositeShapeEditing.movePart(
      fixture(), partIndex: 0, dx: -0.2, dy: 0,
    ), throwsArgumentError);
  });

  test('aligns edges and distributes parts with equal gaps', () {
    final aligned = LayoutCompositeShapeEditing.alignLeft(fixture());
    expect(aligned.parts.map((part) => part.left).toSet(), {0.1});
    final distributed = LayoutCompositeShapeEditing.distributeHorizontally(fixture());
    final gaps = <double>[];
    for (var i = 0; i < distributed.parts.length - 1; i++) {
      final a = distributed.parts[i];
      final b = distributed.parts[i + 1];
      gaps.add(b.left - (a.left + a.width));
    }
    expect(gaps[0], closeTo(gaps[1], 1e-10));
  });

  test('reorders without changing version-pinned references', () {
    final reordered = LayoutCompositeShapeEditing.reorderPart(
      fixture(), fromIndex: 0, toIndex: 2,
    );
    expect(reordered.parts.last.shape.assetId, 'chair');
    expect(reordered.parts.last.shape.version, 2);
    expect(reordered.parts.first.shape.assetId, 'chair');
  });
}

import 'package:alhambra_digit_core/digit_core.dart' show LayoutMetadataAssetReference;
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutCompositeShapeDefinition fixture() => LayoutCompositeShapeDefinition(
  reference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 4),
  displayName: 'Table set',
  parts: const [
    LayoutShapePart(
      partId: 'part-table',
      shape: LayoutMetadataAssetReference(assetId: 'table', version: 2),
      left: 0.1, top: 0.1, width: 0.6, height: 0.6,
    ),
    LayoutShapePart(
      partId: 'part-chair',
      shape: LayoutMetadataAssetReference(assetId: 'chair', version: 3),
      left: 0.2, top: 0.2, width: 0.2, height: 0.2,
    ),
  ],
);

LayoutCompositeShapeDefinition changed(LayoutCompositeShapeDefinition source) =>
    LayoutCompositeShapeDefinition(
      reference: source.reference,
      displayName: 'Revised table set',
      description: source.description,
      parts: [
        source.parts.first,
        LayoutShapePart(
          partId: source.parts.last.partId,
          shape: source.parts.last.shape,
          left: 0.25,
          top: source.parts.last.top,
          width: source.parts.last.width,
          height: source.parts.last.height,
        ),
      ],
    );

void main() {
  test('preview is isolated and commit creates one next immutable version', () {
    final source = fixture();
    final session = LayoutCompositeEditSession(
      baseDefinition: source,
      baseRevision: 12,
    );
    final draft = changed(source);
    session.update(draft);
    expect(session.preview.parts.last.left, 0.25);
    expect(source.parts.last.left, 0.2);

    final commit = session.commit(
      currentReference: source.reference,
      currentRevision: 12,
      nextReference: const LayoutMetadataAssetReference(
        assetId: 'table-set',
        version: 5,
      ),
    );
    expect(commit.definition.reference.version, 5);
    expect(commit.definition.parts.last.left, 0.25);
    expect(commit.lineage.parent.version, 4);
    expect(commit.lineage.asset.version, 5);
    expect(commit.lineage.sourceRevision, 12);
    expect(session.status, LayoutCompositeEditStatus.committed);
    expect(() => session.update(draft), throwsStateError);
  });

  test('stale source version or revision rejects commit without publication', () {
    final source = fixture();
    final session = LayoutCompositeEditSession(
      baseDefinition: source,
      baseRevision: 12,
    );
    session.update(changed(source));
    expect(
      () => session.commit(
        currentReference: const LayoutMetadataAssetReference(
          assetId: 'table-set',
          version: 5,
        ),
        currentRevision: 12,
        nextReference: const LayoutMetadataAssetReference(
          assetId: 'table-set',
          version: 5,
        ),
      ),
      throwsA(isA<LayoutCompositeEditConflict>()),
    );
    expect(session.status, LayoutCompositeEditStatus.open);
    expect(session.preview.parts.last.left, 0.25);
  });

  test('revision mismatch is a conflict even when asset version is unchanged', () {
    final source = fixture();
    final session = LayoutCompositeEditSession(
      baseDefinition: source,
      baseRevision: 12,
    );
    expect(
      () => session.commit(
        currentReference: source.reference,
        currentRevision: 13,
        nextReference: const LayoutMetadataAssetReference(
          assetId: 'table-set',
          version: 5,
        ),
      ),
      throwsA(isA<LayoutCompositeEditConflict>()),
    );
  });

  test('commit requires immediate next version of the same asset', () {
    final source = fixture();
    final session = LayoutCompositeEditSession(
      baseDefinition: source,
      baseRevision: 12,
    );
    expect(
      () => session.commit(
        currentReference: source.reference,
        currentRevision: 12,
        nextReference: const LayoutMetadataAssetReference(
          assetId: 'other-asset',
          version: 5,
        ),
      ),
      throwsArgumentError,
    );
    expect(session.status, LayoutCompositeEditStatus.open);
  });

  test('cancel discards draft and closes the transaction', () {
    final source = fixture();
    final session = LayoutCompositeEditSession(
      baseDefinition: source,
      baseRevision: 12,
    );
    session.update(changed(source));
    session.cancel();
    expect(session.status, LayoutCompositeEditStatus.cancelled);
    expect(() => session.preview, throwsStateError);
    expect(source.parts.last.left, 0.2);
  });

  test('version lineage rejects skipped versions and negative revisions', () {
    expect(
      () => LayoutCompositeVersionLineage(
        asset: const LayoutMetadataAssetReference(assetId: 'table-set', version: 6),
        parent: const LayoutMetadataAssetReference(assetId: 'table-set', version: 4),
        sourceRevision: 1,
      ).validated(),
      throwsArgumentError,
    );
    expect(
      () => LayoutCompositeVersionLineage(
        asset: const LayoutMetadataAssetReference(assetId: 'table-set', version: 5),
        parent: const LayoutMetadataAssetReference(assetId: 'table-set', version: 4),
        sourceRevision: -1,
      ).validated(),
      throwsArgumentError,
    );
  });
}

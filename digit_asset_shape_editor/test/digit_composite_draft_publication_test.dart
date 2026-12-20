import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutPathShapeAsset path(String id, int version) => LayoutPathShapeAsset(
  LayoutShapeDefinition(
    reference: LayoutMetadataAssetReference(assetId: id, version: version),
    displayName: id,
    commands: const [
      LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0, y1: 0),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 0),
      LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
      LayoutPathCommand(operation: LayoutPathOperation.close),
    ],
  ),
);

LayoutCompositeShapeDefinition composite({
  int version = 1,
  String childId = 'chair',
  double left = 0.1,
}) => LayoutCompositeShapeDefinition(
  reference: LayoutMetadataAssetReference(assetId: 'table-set', version: version),
  displayName: 'Table set',
  parts: [
    LayoutShapePart(
      partId: 'part-chair',
      shape: LayoutMetadataAssetReference(assetId: childId, version: 1),
      left: left,
      top: 0.1,
      width: 0.5,
      height: 0.5,
    ),
  ],
);

LayoutCompositeEditSession session({String childId = 'chair'}) {
  final base = composite();
  final value = LayoutCompositeEditSession(baseDefinition: base, baseRevision: 7);
  value.update(composite(childId: childId, left: 0.25));
  return value;
}

LayoutShapeCatalogSnapshot catalog() => LayoutShapeCatalogSnapshot(
  shapes: [
    path('chair', 1),
    LayoutCompositeShapeAsset(composite()),
  ],
);

void main() {
  test('checkpoint round-trips and restores an editable draft', () {
    final original = session();
    final checkpoint = LayoutCompositeDraftCheckpoint.capture(
      original,
      createdAtUtc: DateTime.utc(2026, 12, 16, 10),
    );
    final restored = LayoutCompositeDraftCheckpoint.decode(checkpoint.encode());
    expect(restored.baseReference.version, 1);
    expect(restored.baseRevision, 7);
    expect(restored.candidate.parts.single.left, 0.25);
    expect(restored.createdAtUtc, DateTime.utc(2026, 12, 16, 10));

    final resumed = restored.restoreSession();
    expect(resumed.status, LayoutCompositeEditStatus.open);
    expect(resumed.baseDefinition.reference.version, 1);
    expect(resumed.baseDefinition.parts.single.left, 0.1);
    expect(resumed.preview.parts.single.left, 0.25);
  });

  test('checkpoint rejects changed identity, missing stable IDs and invalid schema', () {
    expect(
      () => LayoutCompositeDraftCheckpoint(
        baseReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        baseRevision: 7,
        baseDefinition: composite(),
        candidate: composite(version: 2),
        createdAtUtc: DateTime.utc(2026),
      ),
      throwsArgumentError,
    );
    expect(
      () => LayoutCompositeDraftCheckpoint.decode(
        '{"schema":"wrong","schemaVersion":1}',
      ),
      throwsFormatException,
    );
    expect(
      () => LayoutCompositeDraftCheckpoint(
        baseReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        baseRevision: -1,
        baseDefinition: composite(),
        candidate: composite(),
        createdAtUtc: DateTime.utc(2026),
      ),
      throwsArgumentError,
    );
  });

  test('publication validates the full prospective catalog and returns atomic plan', () {
    final edit = session();
    final plan = LayoutCompositePublication.prepare(
      session: edit,
      currentCatalog: catalog(),
      currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
      currentRevision: 7,
      nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
    );
    expect(edit.status, LayoutCompositeEditStatus.prepared);
    expect(plan.commit.definition.reference.version, 2);
    expect(plan.expectedBaseRevision, 7);
    expect(plan.catalog.shapes, hasLength(3));
    expect(
      plan.catalog.shapes.where((shape) => shape.reference.assetId == 'table-set'),
      hasLength(2),
    );
    expect(plan.complete(), same(plan.commit));
    expect(edit.status, LayoutCompositeEditStatus.committed);
  });

  test('aborting a prepared publication preserves the draft for retry', () {
    final edit = session();
    final plan = LayoutCompositePublication.prepare(
      session: edit,
      currentCatalog: catalog(),
      currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
      currentRevision: 7,
      nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
    );
    expect(edit.status, LayoutCompositeEditStatus.prepared);
    expect(() => edit.update(composite(left: 0.8)), throwsStateError);
    plan.abort();
    expect(edit.status, LayoutCompositeEditStatus.open);
    expect(edit.preview.parts.single.left, 0.25);

    final retry = LayoutCompositePublication.prepare(
      session: edit,
      currentCatalog: catalog(),
      currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
      currentRevision: 7,
      nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
    );
    expect(retry.commit.definition.parts.single.left, 0.25);
    retry.complete();
    expect(edit.status, LayoutCompositeEditStatus.committed);
  });

  test('prepared session cannot be cancelled or completed twice', () {
    final edit = session();
    final plan = LayoutCompositePublication.prepare(
      session: edit,
      currentCatalog: catalog(),
      currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
      currentRevision: 7,
      nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
    );
    expect(edit.cancel, throwsStateError);
    plan.complete();
    expect(plan.complete, throwsStateError);
    expect(plan.abort, throwsStateError);
  });

  test('invalid dependency leaves edit session open and source catalog unchanged', () {
    final edit = session(childId: 'missing-shape');
    expect(
      () => LayoutCompositePublication.prepare(
        session: edit,
        currentCatalog: catalog(),
        currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        currentRevision: 7,
        nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
      ),
      throwsArgumentError,
    );
    expect(edit.status, LayoutCompositeEditStatus.open);
    expect(catalog().shapes, hasLength(2));
  });

  test('stale revision is rejected before a publication plan is returned', () {
    final edit = session();
    expect(
      () => LayoutCompositePublication.prepare(
        session: edit,
        currentCatalog: catalog(),
        currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        currentRevision: 8,
        nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
      ),
      throwsA(isA<LayoutCompositeEditConflict>()),
    );
    expect(edit.status, LayoutCompositeEditStatus.open);
  });

  test('publication rejects a catalog base with mismatched immutable content', () {
    final edit = session();
    final mismatchedCatalog = LayoutShapeCatalogSnapshot(
      shapes: [path('chair', 1), LayoutCompositeShapeAsset(composite(left: 0.4))],
    );
    expect(
      () => LayoutCompositePublication.prepare(
        session: edit,
        currentCatalog: mismatchedCatalog,
        currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        currentRevision: 7,
        nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
      ),
      throwsArgumentError,
    );
    expect(edit.status, LayoutCompositeEditStatus.open);
  });

  test('publication rejects absent base and duplicate next version', () {
    final edit = session();
    expect(
      () => LayoutCompositePublication.prepare(
        session: edit,
        currentCatalog: LayoutShapeCatalogSnapshot(shapes: [path('chair', 1)]),
        currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        currentRevision: 7,
        nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
      ),
      throwsArgumentError,
    );
    final withNext = LayoutShapeCatalogSnapshot(
      shapes: [...catalog().shapes, LayoutCompositeShapeAsset(composite(version: 2))],
    );
    expect(
      () => LayoutCompositePublication.prepare(
        session: edit,
        currentCatalog: withNext,
        currentReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 1),
        currentRevision: 7,
        nextReference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 2),
      ),
      throwsArgumentError,
    );
    expect(edit.status, LayoutCompositeEditStatus.open);
  });
}

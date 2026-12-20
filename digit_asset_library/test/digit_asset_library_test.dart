import 'package:alhambra_digit_asset_library/digit_asset_library.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

LayoutAssetMetadata metadata(String id, int version, {DateTime? created, DateTime? updated}) =>
    LayoutAssetMetadataCodec.decode({
      'reference': {'assetId': id, 'version': version},
      'kind': 'image',
      'mimeType': 'image/webp',
      'byteLength': 100,
      'sha256': digest,
      'ownerScope': 'workspace',
      'ownerId': 'workspace-a',
      'createdAtUtc': created?.toIso8601String(),
      'updatedAtUtc': updated?.toIso8601String(),
      'variants': <Object?>[],
    });

LayoutLibraryAsset item(String id, {LayoutLibraryAssetStatus status = LayoutLibraryAssetStatus.active, DateTime? requested}) =>
    LayoutLibraryAsset(
      assetId: id,
      versions: [metadata(id, 1), metadata(id, 2)],
      status: status,
      deletionRequestedAtUtc: requested,
    );

void main() {
  test('asset versions are immutable, ordered and monotonically appended', () {
    final original = item('chair');
    final next = original.addVersion(metadata('chair', 3));
    expect(original.latestVersion, 2);
    expect(next.latestVersion, 3);
    expect(next.version(1), isNotNull);
    expect(() => original.addVersion(metadata('chair', 4)), throwsArgumentError);
    expect(() => original.addVersion(metadata('table', 3)), throwsArgumentError);
  });

  test('rejects duplicate or out-of-order versions and inconsistent asset IDs', () {
    expect(() => LayoutLibraryAsset(
      assetId: 'chair',
      versions: [metadata('chair', 2), metadata('chair', 1)],
    ), throwsArgumentError);
    expect(() => LayoutLibraryAsset(
      assetId: 'chair',
      versions: [metadata('other', 1)],
    ), throwsArgumentError);
  });

  test('deletion lifecycle requires timestamp and deleted is terminal', () {
    final active = item('chair');
    expect(() => active.withStatus(LayoutLibraryAssetStatus.pendingDeletion), throwsArgumentError);
    final pending = active.withStatus(
      LayoutLibraryAssetStatus.pendingDeletion,
      requestedAtUtc: DateTime.utc(2026, 1, 1),
    );
    expect(pending.status, LayoutLibraryAssetStatus.pendingDeletion);
    final deleted = pending.withStatus(LayoutLibraryAssetStatus.deleted);
    expect(() => deleted.withStatus(LayoutLibraryAssetStatus.active), throwsStateError);
    expect(() => active.withStatus(LayoutLibraryAssetStatus.deleted), throwsStateError);
  });

  test('validates hierarchical collections and pinned versions', () {
    final snapshot = LayoutAssetLibrarySnapshot(
      assets: [item('chair')],
      collections: [
        LayoutAssetCollection(id: 'furniture', name: 'Furniture'),
        LayoutAssetCollection(
          id: 'chairs',
          name: 'Chairs',
          parentId: 'furniture',
          assets: [const LayoutAssetVersionRef(assetId: 'chair', version: 2)],
        ),
      ],
    );
    expect(snapshot.collections.length, 2);
    expect(() => LayoutAssetLibrarySnapshot(
      assets: [item('chair')],
      collections: [
        LayoutAssetCollection(id: 'a', name: 'A', parentId: 'b'),
        LayoutAssetCollection(id: 'b', name: 'B', parentId: 'a'),
      ],
    ), throwsArgumentError);
    expect(() => LayoutAssetLibrarySnapshot(
      assets: [item('chair')],
      collections: [
        LayoutAssetCollection(id: 'x', name: 'X', assets: [
          const LayoutAssetVersionRef(assetId: 'chair', version: 9),
        ]),
      ],
    ), throwsArgumentError);
  });

  test('reference index prevents collection of referenced versions', () {
    final index = LayoutAssetReferenceIndex(references: [
      const LayoutAssetExternalReference(
        asset: LayoutAssetVersionRef(assetId: 'chair', version: 1),
        consumerType: 'layout',
        consumerId: 'floor-1',
        referenceId: 'floor-1-node-7',
      ),
    ]);
    expect(index.referencesTo(const LayoutAssetVersionRef(assetId: 'chair', version: 1)).length, 1);
    expect(index.referencesTo(const LayoutAssetVersionRef(assetId: 'chair', version: 2)), isEmpty);
  });

  test('garbage collection planner respects status, retention and live references', () {
    final requestedAt = DateTime.utc(2026, 1, 1);
    final pending = item(
      'chair',
      status: LayoutLibraryAssetStatus.pendingDeletion,
      requested: requestedAt,
    );
    final active = item('table');
    final refs = LayoutAssetReferenceIndex(references: [
      const LayoutAssetExternalReference(
        asset: LayoutAssetVersionRef(assetId: 'chair', version: 1),
        consumerType: 'layout',
        consumerId: 'layout-1',
        referenceId: 'node-1',
      ),
    ]);
    final candidates = LayoutAssetGarbageCollectionPlanner.plan(
      assets: [pending, active],
      referenceIndex: refs,
      nowUtc: DateTime.utc(2026, 2, 1),
      retention: const Duration(days: 7),
    );
    expect(candidates.map((c) => c.asset.version), [2]);
  });

  test('collection membership pins a version against garbage collection', () {
    final pending = item('chair', status: LayoutLibraryAssetStatus.pendingDeletion, requested: DateTime.utc(2026, 1, 1));
    final candidates = LayoutAssetGarbageCollectionPlanner.plan(
      assets: [pending],
      referenceIndex: LayoutAssetReferenceIndex(references: []),
      nowUtc: DateTime.utc(2026, 2, 1),
      retention: const Duration(days: 7),
      collections: [LayoutAssetCollection(id: 'furniture', name: 'Furniture', assets: [
        const LayoutAssetVersionRef(assetId: 'chair', version: 2),
      ])],
    );
    expect(candidates.map((c) => c.asset.version), [1]);
  });

  test('rejects duplicate external reference identities', () {
    const ref = LayoutAssetVersionRef(assetId: 'chair', version: 1);
    expect(() => LayoutAssetReferenceIndex(references: [
      const LayoutAssetExternalReference(asset: ref, consumerType: 'layout', consumerId: 'l1', referenceId: 'same'),
      const LayoutAssetExternalReference(asset: ref, consumerType: 'layout', consumerId: 'l2', referenceId: 'same'),
    ]), throwsArgumentError);
  });
}

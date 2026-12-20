import 'package:alhambra_layout_core/layout_core.dart';

enum LayoutLibraryAssetStatus { active, archived, quarantined, pendingDeletion, deleted }

/// Immutable catalog entry containing immutable, monotonically versioned metadata.
final class LayoutLibraryAsset {
  LayoutLibraryAsset({
    required this.assetId,
    required Iterable<LayoutAssetMetadata> versions,
    this.status = LayoutLibraryAssetStatus.active,
    this.createdAtUtc,
    this.updatedAtUtc,
    this.deletionRequestedAtUtc,
  }) : versions = List.unmodifiable(versions) {
    validate();
  }

  final String assetId;
  final List<LayoutAssetMetadata> versions;
  final LayoutLibraryAssetStatus status;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;
  final DateTime? deletionRequestedAtUtc;

  int get latestVersion => versions.isEmpty ? 0 : versions.last.reference.version;
  LayoutAssetMetadata? version(int number) {
    for (final item in versions) {
      if (item.reference.version == number) return item;
    }
    return null;
  }

  LayoutLibraryAsset validate() {
    if (assetId.trim().isEmpty || versions.isEmpty) {
      throw ArgumentError('A library asset requires an ID and at least one version.');
    }
    var previous = 0;
    for (final item in versions) {
      item.validated();
      if (item.reference.assetId != assetId || item.reference.version <= previous) {
        throw ArgumentError('Asset versions must use this asset ID and increase strictly.');
      }
      previous = item.reference.version;
    }
    if (createdAtUtc != null && updatedAtUtc != null && updatedAtUtc!.isBefore(createdAtUtc!)) {
      throw ArgumentError('Asset update time cannot precede creation time.');
    }
    if (status == LayoutLibraryAssetStatus.pendingDeletion && deletionRequestedAtUtc == null) {
      throw ArgumentError('Pending deletion requires a request timestamp.');
    }
    if (status != LayoutLibraryAssetStatus.pendingDeletion && deletionRequestedAtUtc != null) {
      throw ArgumentError('Deletion request timestamp is only valid while pending deletion.');
    }
    return this;
  }

  LayoutLibraryAsset addVersion(LayoutAssetMetadata metadata) {
    metadata.validated();
    if (status == LayoutLibraryAssetStatus.deleted || status == LayoutLibraryAssetStatus.pendingDeletion) {
      throw StateError('Cannot add a version while asset is $status.');
    }
    if (metadata.reference.assetId != assetId || metadata.reference.version != latestVersion + 1) {
      throw ArgumentError('New versions must use the same asset ID and next version number.');
    }
    return LayoutLibraryAsset(
      assetId: assetId,
      versions: [...versions, metadata],
      status: status,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: metadata.updatedAtUtc,
    );
  }

  LayoutLibraryAsset withStatus(LayoutLibraryAssetStatus next, {DateTime? requestedAtUtc}) {
    if (status == LayoutLibraryAssetStatus.deleted) {
      throw StateError('Deleted assets are terminal.');
    }
    final allowed = switch (status) {
      LayoutLibraryAssetStatus.active => {
        LayoutLibraryAssetStatus.archived,
        LayoutLibraryAssetStatus.quarantined,
        LayoutLibraryAssetStatus.pendingDeletion,
      },
      LayoutLibraryAssetStatus.archived => {
        LayoutLibraryAssetStatus.active,
        LayoutLibraryAssetStatus.quarantined,
        LayoutLibraryAssetStatus.pendingDeletion,
      },
      LayoutLibraryAssetStatus.quarantined => {
        LayoutLibraryAssetStatus.active,
        LayoutLibraryAssetStatus.archived,
        LayoutLibraryAssetStatus.pendingDeletion,
      },
      LayoutLibraryAssetStatus.pendingDeletion => {
        LayoutLibraryAssetStatus.active,
        LayoutLibraryAssetStatus.deleted,
      },
      LayoutLibraryAssetStatus.deleted => <LayoutLibraryAssetStatus>{},
    };
    if (!allowed.contains(next)) {
      throw StateError('Invalid asset lifecycle transition: $status -> $next.');
    }
    if (next == LayoutLibraryAssetStatus.pendingDeletion && requestedAtUtc == null) {
      throw ArgumentError('A deletion request timestamp is required.');
    }
    return LayoutLibraryAsset(
      assetId: assetId,
      versions: versions,
      status: next,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
      deletionRequestedAtUtc: next == LayoutLibraryAssetStatus.pendingDeletion ? requestedAtUtc : null,
    );
  }
}

/// A named folder/collection. Parent IDs form a forest; membership pins versions.
final class LayoutAssetCollection {
  LayoutAssetCollection({
    required this.id,
    required this.name,
    Iterable<LayoutAssetVersionRef> assets = const [],
    this.parentId,
    this.description,
  }) : assets = List.unmodifiable(assets) {
    validate();
  }

  final String id;
  final String name;
  final String? parentId;
  final String? description;
  final List<LayoutAssetVersionRef> assets;

  LayoutAssetCollection validate() {
    if (id.trim().isEmpty || name.trim().isEmpty || (parentId != null && parentId!.trim().isEmpty)) {
      throw ArgumentError('Collection identity, name and optional parent must be nonblank.');
    }
    final keys = assets.map((asset) => '${asset.assetId}@${asset.version}').toSet();
    if (keys.length != assets.length) throw ArgumentError('Collection asset references must be unique.');
    for (final asset in assets) { asset.validated(); }
    return this;
  }
}

/// Explicit external usage; no inference from opaque node properties.
final class LayoutAssetExternalReference {
  const LayoutAssetExternalReference({
    required this.asset,
    required this.consumerType,
    required this.consumerId,
    required this.referenceId,
  });
  final LayoutAssetVersionRef asset;
  final String consumerType;
  final String consumerId;
  final String referenceId;

  void validate() {
    asset.validated();
    if (consumerType.trim().isEmpty || consumerId.trim().isEmpty || referenceId.trim().isEmpty) {
      throw ArgumentError('External asset references require consumer and reference identities.');
    }
  }
}

/// Immutable snapshot of a host-supplied reference index.
final class LayoutAssetReferenceIndex {
  LayoutAssetReferenceIndex({required Iterable<LayoutAssetExternalReference> references})
      : references = List.unmodifiable(references) {
    for (final item in this.references) { item.validate(); }
    final ids = this.references.map((item) => item.referenceId).toSet();
    if (ids.length != this.references.length) throw ArgumentError('Reference IDs must be unique.');
  }

  final List<LayoutAssetExternalReference> references;

  List<LayoutAssetExternalReference> referencesTo(LayoutAssetVersionRef asset) =>
      List.unmodifiable(references.where((item) =>
          item.asset.assetId == asset.assetId && item.asset.version == asset.version));
}

/// A conservative, non-executing deletion proposal. Hosts must recheck under
/// authorization and transaction immediately before deleting any bytes.
final class LayoutAssetGarbageCollectionCandidate {
  const LayoutAssetGarbageCollectionCandidate({
    required this.asset,
    required this.eligibleAfterUtc,
  });
  final LayoutAssetVersionRef asset;
  final DateTime eligibleAfterUtc;
}

abstract final class LayoutAssetGarbageCollectionPlanner {
  static List<LayoutAssetGarbageCollectionCandidate> plan({
    required Iterable<LayoutLibraryAsset> assets,
    required LayoutAssetReferenceIndex referenceIndex,
    required DateTime nowUtc,
    required Duration retention,
    Iterable<LayoutAssetCollection> collections = const [],
  }) {
    if (retention.isNegative) throw ArgumentError.value(retention, 'retention');
    final now = nowUtc.toUtc();
    final candidates = <LayoutAssetGarbageCollectionCandidate>[];
    final collectionPins = <String>{};
    for (final collection in collections) {
      collection.validate();
      collectionPins.addAll(collection.assets.map((ref) => '${ref.assetId}@${ref.version}'));
    }
    for (final item in assets) {
      item.validate();
      if (item.status != LayoutLibraryAssetStatus.pendingDeletion) continue;
      final requested = item.deletionRequestedAtUtc!.toUtc();
      final eligibleAt = requested.add(retention);
      if (eligibleAt.isAfter(now)) continue;
      for (final version in item.versions) {
        final ref = LayoutAssetVersionRef(
          assetId: item.assetId,
          version: version.reference.version,
        );
        final key = '${ref.assetId}@${ref.version}';
        if (referenceIndex.referencesTo(ref).isEmpty && !collectionPins.contains(key)) {
          candidates.add(LayoutAssetGarbageCollectionCandidate(
            asset: ref,
            eligibleAfterUtc: eligibleAt,
          ));
        }
      }
    }
    return List.unmodifiable(candidates);
  }
}

/// Immutable catalog snapshot with validated collection hierarchy and asset pins.
final class LayoutAssetLibrarySnapshot {
  LayoutAssetLibrarySnapshot({
    required Iterable<LayoutLibraryAsset> assets,
    required Iterable<LayoutAssetCollection> collections,
  })  : assets = List.unmodifiable(assets),
        collections = List.unmodifiable(collections) {
    validate();
  }

  final List<LayoutLibraryAsset> assets;
  final List<LayoutAssetCollection> collections;

  LayoutAssetLibrarySnapshot validate() {
    final assetIds = <String>{};
    for (final asset in assets) {
      asset.validate();
      if (!assetIds.add(asset.assetId)) throw ArgumentError('Library asset IDs must be unique.');
    }
    final collectionById = <String, LayoutAssetCollection>{};
    for (final collection in collections) {
      collection.validate();
      if (collectionById.containsKey(collection.id)) throw ArgumentError('Collection IDs must be unique.');
      collectionById[collection.id] = collection;
    }
    for (final collection in collections) {
      final parent = collection.parentId;
      if (parent != null && !collectionById.containsKey(parent)) {
        throw ArgumentError('Unknown parent collection: $parent');
      }
      final seen = <String>{collection.id};
      var cursor = parent;
      while (cursor != null) {
        if (!seen.add(cursor)) throw ArgumentError('Collection hierarchy contains a cycle.');
        cursor = collectionById[cursor]!.parentId;
      }
      for (final ref in collection.assets) {
        final asset = assets.where((item) => item.assetId == ref.assetId);
        if (asset.isEmpty || asset.first.version(ref.version) == null) {
          throw ArgumentError('Collection references an unknown asset version: ${ref.assetId}@${ref.version}.');
        }
      }
    }
    return this;
  }
}

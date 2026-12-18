import 'dart:convert';

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:alhambra_layout_shape/layout_asset_shape.dart';

import 'layout_composite_edit_session.dart';

/// Portable, host-storable checkpoint for one composite edit draft.
///
/// The checkpoint contains only validated shape JSON and optimistic source
/// metadata. It has no storage path, tenant claim, credentials or binary data.
final class LayoutCompositeDraftCheckpoint {
  LayoutCompositeDraftCheckpoint({
    required this.baseReference,
    required this.baseRevision,
    required this.baseDefinition,
    required this.candidate,
    required this.createdAtUtc,
  }) {
    baseReference.validate();
    if (baseRevision < 0) {
      throw ArgumentError.value(baseRevision, 'baseRevision');
    }
    if (createdAtUtc.isUtc == false) {
      throw ArgumentError.value(createdAtUtc, 'createdAtUtc', 'Must be UTC.');
    }
    baseDefinition.validated();
    candidate.validated();
    if (baseDefinition.reference.assetId != baseReference.assetId ||
        baseDefinition.reference.version != baseReference.version ||
        candidate.reference.assetId != baseReference.assetId ||
        candidate.reference.version != baseReference.version ||
        baseDefinition.parts.any((part) => part.partId == null) ||
        candidate.parts.any((part) => part.partId == null)) {
      throw ArgumentError(
        'Checkpoint candidate must retain the base reference and stable part IDs.',
      );
    }
  }

  final LayoutMetadataAssetReference baseReference;
  final int baseRevision;
  final LayoutCompositeShapeDefinition baseDefinition;
  final LayoutCompositeShapeDefinition candidate;
  final DateTime createdAtUtc;

  factory LayoutCompositeDraftCheckpoint.capture(
    LayoutCompositeEditSession session, {
    required DateTime createdAtUtc,
  }) => LayoutCompositeDraftCheckpoint(
    baseReference: session.baseDefinition.reference,
    baseRevision: session.baseRevision,
    baseDefinition: session.baseDefinition,
    candidate: session.preview,
    createdAtUtc: createdAtUtc.toUtc(),
  );

  /// Restores an open transaction. The host must still re-check the base
  /// reference and revision before publication.
  LayoutCompositeEditSession restoreSession() {
    final session = LayoutCompositeEditSession(
      baseDefinition: baseDefinition,
      baseRevision: baseRevision,
    );
    session.update(candidate);
    return session;
  }

  String encode() => jsonEncode({
    'schema': 'alhambra.layout.composite-draft',
    'schemaVersion': 1,
    'baseReference': baseReference.toJson(),
    'baseRevision': baseRevision,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'baseDefinition': jsonDecode(
      LayoutShapeAssetCodec.encode(LayoutCompositeShapeAsset(baseDefinition)),
    ),
    'candidate': jsonDecode(
      LayoutShapeAssetCodec.encode(LayoutCompositeShapeAsset(candidate)),
    ),
  });

  factory LayoutCompositeDraftCheckpoint.decode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Draft checkpoint must be an object.');
    }
    if (decoded['schema'] != 'alhambra.layout.composite-draft' ||
        decoded['schemaVersion'] != 1) {
      throw const FormatException('Unsupported composite draft checkpoint.');
    }
    final referenceJson = _stringMap(decoded['baseReference'], 'baseReference');
    final reference = LayoutMetadataAssetReference.fromJson(referenceJson);
    final revision = decoded['baseRevision'];
    final created = decoded['createdAtUtc'];
    if (revision is! int || created is! String) {
      throw const FormatException('Invalid composite draft checkpoint metadata.');
    }
    final createdAt = DateTime.tryParse(created);
    if (createdAt == null || !createdAt.isUtc) {
      throw const FormatException('Checkpoint timestamp must be a UTC ISO-8601 value.');
    }
    final baseAsset = LayoutShapeAssetCodec.decode(
      jsonEncode(decoded['baseDefinition']),
    );
    final candidateAsset = LayoutShapeAssetCodec.decode(
      jsonEncode(decoded['candidate']),
    );
    if (baseAsset is! LayoutCompositeShapeAsset ||
        candidateAsset is! LayoutCompositeShapeAsset) {
      throw const FormatException('Checkpoint candidate must be a composite shape.');
    }
    try {
      return LayoutCompositeDraftCheckpoint(
        baseReference: reference,
        baseRevision: revision,
        baseDefinition: baseAsset.definition,
        candidate: candidateAsset.definition,
        createdAtUtc: createdAt,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid composite draft checkpoint: $error');
    }
  }
}

/// A validated, immutable candidate for host-side atomic publication.
///
/// [catalog] is a prospective catalog snapshot containing the new version.
/// It is not persisted or made visible by this package. Preparing a plan
/// locks the edit session; the host must call [complete] only after its
/// durable transaction succeeds, or [abort] when that transaction fails.
final class LayoutCompositePublicationPlan {
  LayoutCompositePublicationPlan._({
    required this.commit,
    required this.expectedBaseReference,
    required this.expectedBaseRevision,
    required this.catalog,
    required LayoutCompositeEditSession session,
  }) : _session = session;

  final LayoutCompositeEditCommit commit;
  final LayoutMetadataAssetReference expectedBaseReference;
  final int expectedBaseRevision;
  final LayoutShapeCatalogSnapshot catalog;
  final LayoutCompositeEditSession _session;

  /// Marks the in-memory session committed after durable host publication.
  LayoutCompositeEditCommit complete() => _session.completePreparedCommit();

  /// Releases the draft for retry when the host transaction did not commit.
  void abort() => _session.abortPreparedCommit();
}

/// Prepares publication only after validating the complete prospective
/// version-pinned catalog. The host must atomically re-check the expected base
/// and revision, append metadata through LayoutLibraryAsset.addVersion, and
/// publish the catalog/pointer in its own transaction.
abstract final class LayoutCompositePublication {
  static LayoutCompositePublicationPlan prepare({
    required LayoutCompositeEditSession session,
    required LayoutShapeCatalogSnapshot currentCatalog,
    required LayoutMetadataAssetReference currentReference,
    required int currentRevision,
    required LayoutMetadataAssetReference nextReference,
  }) {
    currentCatalog.validate();
    final base = session.baseDefinition.reference;
    final baseAsset = currentCatalog.shapes.where(
      (shape) => shape.reference.assetId == base.assetId &&
          shape.reference.version == base.version,
    );
    if (baseAsset.length != 1 || baseAsset.single is! LayoutCompositeShapeAsset) {
      throw ArgumentError('The exact base composite version is absent from the catalog.');
    }
    final catalogBase = (baseAsset.single as LayoutCompositeShapeAsset).definition;
    if (LayoutShapeAssetCodec.encode(LayoutCompositeShapeAsset(catalogBase)) !=
        LayoutShapeAssetCodec.encode(LayoutCompositeShapeAsset(session.baseDefinition))) {
      throw ArgumentError('The catalog base definition does not match the edit session base.');
    }
    final nextExists = currentCatalog.shapes.any(
      (shape) => shape.reference.assetId == nextReference.assetId &&
          shape.reference.version == nextReference.version,
    );
    if (nextExists) {
      throw ArgumentError('The next composite version already exists in the catalog.');
    }

    final draft = session.preview;
    final candidate = LayoutCompositeShapeDefinition(
      reference: nextReference,
      displayName: draft.displayName,
      description: draft.description,
      parts: draft.parts,
    ).validated();
    final prospectiveCatalog = LayoutShapeCatalogSnapshot(
      shapes: [
        ...currentCatalog.shapes,
        LayoutCompositeShapeAsset(candidate),
      ],
      limits: currentCatalog.limits,
    );

    // Lock the exact candidate only after all local validation succeeds.
    final commit = session.prepareCommit(
      currentReference: currentReference,
      currentRevision: currentRevision,
      nextReference: nextReference,
    );
    return LayoutCompositePublicationPlan._(
      commit: commit,
      expectedBaseReference: base,
      expectedBaseRevision: session.baseRevision,
      catalog: prospectiveCatalog,
      session: session,
    );
  }
}

Map<String, Object?> _stringMap(Object? value, String label) {
  if (value is! Map) throw FormatException('$label must be an object.');
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) throw FormatException('$label keys must be strings.');
    result[entry.key as String] = entry.value;
  }
  return result;
}

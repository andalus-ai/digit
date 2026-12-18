import 'package:alhambra_layout_core/layout_core.dart';

import 'package:alhambra_layout_shape/layout_asset_shape.dart';

/// Lifecycle of an in-memory composite edit transaction.
enum LayoutCompositeEditStatus { open, prepared, committed, cancelled }

/// Conflict raised when the source version or host revision changed after the
/// edit session was opened. The host should reload and explicitly rebase/retry.
final class LayoutCompositeEditConflict implements Exception {
  const LayoutCompositeEditConflict({
    required this.expectedReference,
    required this.actualReference,
    required this.expectedRevision,
    required this.actualRevision,
  });

  final LayoutMetadataAssetReference expectedReference;
  final LayoutMetadataAssetReference actualReference;
  final int expectedRevision;
  final int actualRevision;

  @override
  String toString() =>
      'Composite edit conflict: expected ${expectedReference.assetId}@'
      '${expectedReference.version} revision $expectedRevision, got '
      '${actualReference.assetId}@${actualReference.version} '
      'revision $actualRevision.';
}

/// A single-parent immutable version lineage edge. It is metadata only; the
/// host persists and authorizes the actual asset versions.
final class LayoutCompositeVersionLineage {
  const LayoutCompositeVersionLineage({
    required this.asset,
    required this.parent,
    required this.sourceRevision,
  });

  final LayoutMetadataAssetReference asset;
  final LayoutMetadataAssetReference parent;
  final int sourceRevision;

  LayoutCompositeVersionLineage validated() {
    asset.validate();
    parent.validate();
    if (asset.assetId != parent.assetId ||
        asset.version != parent.version + 1 ||
        sourceRevision < 0) {
      throw ArgumentError(
        'A composite version must directly follow its parent and carry a '
        'nonnegative source revision.',
      );
    }
    return this;
  }
}

/// Result of one successful transaction commit. The host can pass
/// [definition] to its existing immutable asset-library version publication
/// flow; this package does not persist or publish it.
final class LayoutCompositeEditCommit {
  const LayoutCompositeEditCommit({
    required this.definition,
    required this.lineage,
  });

  final LayoutCompositeShapeDefinition definition;
  final LayoutCompositeVersionLineage lineage;
}

/// Isolated, in-memory transaction for editing one published composite.
///
/// Preview updates never mutate [baseDefinition]. A successful commit checks
/// both the exact base asset version and the host's optimistic revision before
/// assigning the caller-provided next version reference. Hosts own ID
/// allocation, persistence, authorization, audit, catalog publication and
/// durable undo/redo.
final class LayoutCompositeEditSession {
  LayoutCompositeEditSession({
    required LayoutCompositeShapeDefinition baseDefinition,
    required this.baseRevision,
  }) : baseDefinition = baseDefinition,
       _draft = baseDefinition {
    if (baseRevision < 0) {
      throw ArgumentError.value(baseRevision, 'baseRevision');
    }
    _validateDefinition(baseDefinition);
  }

  final LayoutCompositeShapeDefinition baseDefinition;
  final int baseRevision;
  LayoutCompositeShapeDefinition _draft;
  LayoutCompositeEditStatus _status = LayoutCompositeEditStatus.open;
  LayoutCompositeEditCommit? _preparedCommit;

  LayoutCompositeShapeDefinition get preview {
    _requireOpen();
    return _draft;
  }

  LayoutCompositeEditStatus get status => _status;

  /// Replaces the transient preview with a validated immutable candidate.
  /// The candidate must remain on the original asset version until commit.
  LayoutCompositeShapeDefinition update(
    LayoutCompositeShapeDefinition candidate,
  ) {
    _requireOpen();
    _validateDefinition(candidate);
    if (!_sameReference(candidate.reference, baseDefinition.reference)) {
      throw ArgumentError(
        'A draft must retain its base asset reference until publication.',
      );
    }
    _draft = candidate;
    return _draft;
  }

  /// Prepares a commit and locks the draft without consuming the session.
  ///
  /// The host can persist the returned immutable commit and prospective
  /// catalog in its transaction. Call [completePreparedCommit] only after
  /// that durable transaction succeeds, or [abortPreparedCommit] if it fails.
  LayoutCompositeEditCommit prepareCommit({
    required LayoutMetadataAssetReference currentReference,
    required int currentRevision,
    required LayoutMetadataAssetReference nextReference,
  }) {
    _requireOpen();
    currentReference.validate();
    nextReference.validate();
    if (currentRevision < 0) {
      throw ArgumentError.value(currentRevision, 'currentRevision');
    }
    if (!_sameReference(currentReference, baseDefinition.reference) ||
        currentRevision != baseRevision) {
      throw LayoutCompositeEditConflict(
        expectedReference: baseDefinition.reference,
        actualReference: currentReference,
        expectedRevision: baseRevision,
        actualRevision: currentRevision,
      );
    }
    if (nextReference.assetId != baseDefinition.reference.assetId ||
        nextReference.version != baseDefinition.reference.version + 1) {
      throw ArgumentError(
        'The published reference must be the immediate next version of the '
        'same composite asset.',
      );
    }

    final published = LayoutCompositeShapeDefinition(
      reference: nextReference,
      displayName: _draft.displayName,
      description: _draft.description,
      parts: _draft.parts,
    ).validated();
    _validateDefinition(published);
    final lineage = LayoutCompositeVersionLineage(
      asset: nextReference,
      parent: baseDefinition.reference,
      sourceRevision: baseRevision,
    ).validated();
    final commit = LayoutCompositeEditCommit(
      definition: published,
      lineage: lineage,
    );
    _preparedCommit = commit;
    _status = LayoutCompositeEditStatus.prepared;
    return commit;
  }

  /// Completes a prepared commit after the host confirms durable publication.
  LayoutCompositeEditCommit completePreparedCommit() {
    if (_status != LayoutCompositeEditStatus.prepared ||
        _preparedCommit == null) {
      throw StateError('Composite edit session has no prepared commit.');
    }
    final commit = _preparedCommit!;
    _preparedCommit = null;
    _status = LayoutCompositeEditStatus.committed;
    return commit;
  }

  /// Releases a prepared draft after the host transaction fails or is aborted.
  /// The candidate remains available for an explicit retry.
  void abortPreparedCommit() {
    if (_status != LayoutCompositeEditStatus.prepared ||
        _preparedCommit == null) {
      throw StateError('Composite edit session has no prepared commit.');
    }
    _preparedCommit = null;
    _status = LayoutCompositeEditStatus.open;
  }

  /// Convenience for callers that only need an in-memory commit.
  /// Durable hosts should use prepare/complete around their transaction.
  LayoutCompositeEditCommit commit({
    required LayoutMetadataAssetReference currentReference,
    required int currentRevision,
    required LayoutMetadataAssetReference nextReference,
  }) {
    prepareCommit(
      currentReference: currentReference,
      currentRevision: currentRevision,
      nextReference: nextReference,
    );
    return completePreparedCommit();
  }

  /// Discards the transient draft. The immutable source remains untouched.
  void cancel() {
    _requireOpen();
    _status = LayoutCompositeEditStatus.cancelled;
  }

  void _requireOpen() {
    if (_status != LayoutCompositeEditStatus.open) {
      throw StateError('Composite edit session is $_status.');
    }
  }

  static void _validateDefinition(LayoutCompositeShapeDefinition definition) {
    definition.validated();
    if (definition.parts.any((part) => part.partId == null)) {
      throw ArgumentError('Composite edit sessions require stable part IDs.');
    }
  }

  static bool _sameReference(
    LayoutMetadataAssetReference a,
    LayoutMetadataAssetReference b,
  ) =>
      a.assetId == b.assetId && a.version == b.version;
}

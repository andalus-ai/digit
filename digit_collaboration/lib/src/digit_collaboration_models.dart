import 'package:alhambra_layout_core/layout_core.dart';

/// A participant's ephemeral presence in one editor document.
final class LayoutEditorPresence {
  LayoutEditorPresence({
    required this.participantId,
    required this.sessionId,
    required this.displayName,
    required this.lastSeenAt,
    this.avatarAssetId,
    this.cursorX,
    this.cursorY,
    Iterable<String> selectedNodeIds = const [],
    this.activeAsset,
  }) : selectedNodeIds = List.unmodifiable(selectedNodeIds) {
    if (participantId.trim().isEmpty ||
        sessionId.trim().isEmpty ||
        displayName.trim().isEmpty) {
      throw ArgumentError('Presence identity and display name are required.');
    }
    _requireUtc(lastSeenAt, 'lastSeenAt');
    if ((cursorX == null) != (cursorY == null) ||
        (cursorX != null && (!cursorX.isFinite || !cursorY!.isFinite))) {
      throw ArgumentError('Cursor coordinates must both be finite or absent.');
    }
    if (this.selectedNodeIds.any((id) => id.trim().isEmpty) ||
        this.selectedNodeIds.toSet().length != this.selectedNodeIds.length) {
      throw ArgumentError('Selected node IDs must be nonblank and unique.');
    }
    activeAsset?.validate();
  }

  final String participantId;
  final String sessionId;
  final String displayName;
  final String? avatarAssetId;
  final DateTime lastSeenAt;
  final double? cursorX;
  final double? cursorY;
  final List<String> selectedNodeIds;
  final LayoutMetadataAssetReference? activeAsset;

  bool isFreshAt(DateTime nowUtc, Duration ttl) {
    _requireUtc(nowUtc, 'nowUtc');
    if (ttl <= Duration.zero) {
      throw ArgumentError.value(ttl, 'ttl');
    }
    return !lastSeenAt.isAfter(nowUtc) &&
        nowUtc.difference(lastSeenAt) <= ttl;
  }
}

/// Snapshot replacement is intentional: the transport/host owns ordering and
/// expiry; consumers never infer presence by merging out-of-order messages.
final class LayoutPresenceSnapshot {
  LayoutPresenceSnapshot({
    required this.documentId,
    required this.capturedAt,
    required Iterable<LayoutEditorPresence> participants,
  }) : participants = List.unmodifiable(participants) {
    if (documentId.trim().isEmpty) {
      throw ArgumentError.value(documentId, 'documentId');
    }
    _requireUtc(capturedAt, 'capturedAt');
    final sessions = this.participants.map((p) => p.sessionId).toSet();
    if (sessions.length != this.participants.length) {
      throw ArgumentError('Presence session IDs must be unique per snapshot.');
    }
  }

  final String documentId;
  final DateTime capturedAt;
  final List<LayoutEditorPresence> participants;

  List<LayoutEditorPresence> freshParticipants(Duration ttl) =>
      participants.where((p) => p.isFreshAt(capturedAt, ttl)).toList();
}

/// A server-issued edit lease. [fencingToken] must increase whenever ownership
/// is reassigned; stale holders must be rejected by the host at commit time.
final class LayoutEditLease {
  const LayoutEditLease({
    required this.asset,
    required this.ownerParticipantId,
    required this.ownerSessionId,
    required this.fencingToken,
    required this.expiresAt,
  });

  final LayoutMetadataAssetReference asset;
  final String ownerParticipantId;
  final String ownerSessionId;
  final int fencingToken;
  final DateTime expiresAt;

  LayoutEditLease validated() {
    asset.validate();
    if (ownerParticipantId.trim().isEmpty ||
        ownerSessionId.trim().isEmpty ||
        fencingToken <= 0) {
      throw ArgumentError('Lease owner and positive fencing token required.');
    }
    _requireUtc(expiresAt, 'expiresAt');
    return this;
  }

  bool isActiveAt(DateTime nowUtc) {
    validated();
    _requireUtc(nowUtc, 'nowUtc');
    return expiresAt.isAfter(nowUtc);
  }

  bool isOwnedBy(String participantId, String sessionId) =>
      ownerParticipantId == participantId && ownerSessionId == sessionId;
}

enum LayoutLeaseDisposition {
  unowned,
  ownedBySelf,
  ownedByOther,
  expired,
  stale,
}

/// Deterministic lease interpretation. Caller supplies authoritative time and
/// the last observed fencing token; this type never reads a local clock.
LayoutLeaseDisposition classifyLayoutLease({
  required LayoutEditLease? lease,
  required String participantId,
  required String sessionId,
  required DateTime nowUtc,
  required int highestObservedFencingToken,
}) {
  _requireUtc(nowUtc, 'nowUtc');
  if (highestObservedFencingToken < 0) {
    throw ArgumentError.value(
      highestObservedFencingToken,
      'highestObservedFencingToken',
    );
  }
  if (lease == null) return LayoutLeaseDisposition.unowned;
  lease.validated();
  if (lease.fencingToken < highestObservedFencingToken) {
    return LayoutLeaseDisposition.stale;
  }
  if (!lease.isActiveAt(nowUtc)) return LayoutLeaseDisposition.expired;
  return lease.isOwnedBy(participantId, sessionId)
      ? LayoutLeaseDisposition.ownedBySelf
      : LayoutLeaseDisposition.ownedByOther;
}

/// Request contract only. The host must perform acquire/renew/release
/// atomically and verify the fencing token on every write.
final class LayoutEditLeaseRequest {
  const LayoutEditLeaseRequest({
    required this.asset,
    required this.participantId,
    required this.sessionId,
    required this.requestedTtl,
    this.expectedFencingToken,
  });

  final LayoutMetadataAssetReference asset;
  final String participantId;
  final String sessionId;
  final Duration requestedTtl;
  final int? expectedFencingToken;

  LayoutEditLeaseRequest validated() {
    asset.validate();
    if (participantId.trim().isEmpty ||
        sessionId.trim().isEmpty ||
        requestedTtl <= Duration.zero ||
        (expectedFencingToken != null && expectedFencingToken! <= 0)) {
      throw ArgumentError('Invalid edit lease request.');
    }
    return this;
  }
}

enum LayoutCollaborationChangeKind { versionPublished, leaseChanged }

/// Small notification envelope; consumers reload the authoritative snapshot
/// instead of treating this event as a replicated document mutation.
final class LayoutCollaborationChange {
  LayoutCollaborationChange({
    required this.changeId,
    required this.kind,
    required this.asset,
    required this.actorParticipantId,
    required this.actorSessionId,
    required this.occurredAt,
    this.previousAsset,
    this.sourceRevision,
    Iterable<String> changedPartIds = const [],
  }) : changedPartIds = List.unmodifiable(changedPartIds) {
    if (changeId.trim().isEmpty ||
        actorParticipantId.trim().isEmpty ||
        actorSessionId.trim().isEmpty) {
      throw ArgumentError('Change and actor identities are required.');
    }
    asset.validate();
    _requireUtc(occurredAt, 'occurredAt');
    previousAsset?.validate();
    if (kind == LayoutCollaborationChangeKind.versionPublished) {
      if (previousAsset == null ||
          previousAsset!.assetId != asset.assetId ||
          previousAsset!.version + 1 != asset.version ||
          sourceRevision == null ||
          sourceRevision! < 0) {
        throw ArgumentError('Published change requires immediate version lineage.');
      }
    }
    if (kind == LayoutCollaborationChangeKind.leaseChanged &&
        (previousAsset != null || sourceRevision != null)) {
      throw ArgumentError('Lease changes cannot carry version lineage.');
    }
    if (this.changedPartIds.any((id) => id.trim().isEmpty) ||
        this.changedPartIds.toSet().length != this.changedPartIds.length) {
      throw ArgumentError('Changed part IDs must be nonblank and unique.');
    }
  }

  final String changeId;
  final LayoutCollaborationChangeKind kind;
  final LayoutMetadataAssetReference asset;
  final LayoutMetadataAssetReference? previousAsset;
  final String actorParticipantId;
  final String actorSessionId;
  final DateTime occurredAt;
  final int? sourceRevision;
  final List<String> changedPartIds;
}

/// A conflict observation, not a resolution or automatic rebase instruction.
final class LayoutCollaborationConflict {
  const LayoutCollaborationConflict({
    required this.expectedAsset,
    required this.actualAsset,
    required this.expectedRevision,
    required this.actualRevision,
    required this.observedAt,
  });

  final LayoutMetadataAssetReference expectedAsset;
  final LayoutMetadataAssetReference actualAsset;
  final int expectedRevision;
  final int actualRevision;
  final DateTime observedAt;

  LayoutCollaborationConflict validated() {
    expectedAsset.validate();
    actualAsset.validate();
    _requireUtc(observedAt, 'observedAt');
    if (expectedRevision < 0 || actualRevision < 0) {
      throw ArgumentError('Conflict revisions must be nonnegative.');
    }
    return this;
  }
}

void _requireUtc(DateTime value, String name) {
  if (!value.isUtc) {
    throw ArgumentError('$name must be a UTC DateTime.');
  }
}

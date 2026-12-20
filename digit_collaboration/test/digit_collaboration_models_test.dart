import 'package:alhambra_digit_collaboration/digit_collaboration.dart';
import 'package:test/test.dart';

void main() {
  final asset = LayoutMetadataAssetReference(assetId: 'floor-a', version: 3);
  final now = DateTime.utc(2026, 12, 17, 1);

  group('presence', () {
    test('filters stale and future-dated participants deterministically', () {
      final snapshot = LayoutPresenceSnapshot(
        documentId: 'doc-1',
        capturedAt: now,
        participants: [
          LayoutEditorPresence(
            participantId: 'p1',
            sessionId: 's1',
            displayName: 'Editor One',
            lastSeenAt: now.subtract(const Duration(seconds: 10)),
          ),
          LayoutEditorPresence(
            participantId: 'p2',
            sessionId: 's2',
            displayName: 'Editor Two',
            lastSeenAt: now.add(const Duration(seconds: 1)),
          ),
        ],
      );
      expect(
        snapshot.freshParticipants(const Duration(seconds: 30)).length,
        1,
      );
    });

    test('rejects duplicate sessions and invalid cursor pairs', () {
      expect(
        () => LayoutPresenceSnapshot(
          documentId: 'doc',
          capturedAt: now,
          participants: [
            LayoutEditorPresence(
              participantId: 'p1',
              sessionId: 'same',
              displayName: 'One',
              lastSeenAt: now,
            ),
            LayoutEditorPresence(
              participantId: 'p2',
              sessionId: 'same',
              displayName: 'Two',
              lastSeenAt: now,
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => LayoutEditorPresence(
          participantId: 'p',
          sessionId: 's',
          displayName: 'P',
          lastSeenAt: now,
          cursorX: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('leases', () {
    test('classifies ownership, expiry and stale fencing tokens', () {
      final lease = LayoutEditLease(
        asset: asset,
        ownerParticipantId: 'p1',
        ownerSessionId: 's1',
        fencingToken: 8,
        expiresAt: now.add(const Duration(minutes: 1)),
      );
      expect(
        classifyLayoutLease(
          lease: lease,
          participantId: 'p1',
          sessionId: 's1',
          nowUtc: now,
          highestObservedFencingToken: 8,
        ),
        LayoutLeaseDisposition.ownedBySelf,
      );
      expect(
        classifyLayoutLease(
          lease: lease,
          participantId: 'p2',
          sessionId: 's2',
          nowUtc: now,
          highestObservedFencingToken: 8,
        ),
        LayoutLeaseDisposition.ownedByOther,
      );
      expect(
        classifyLayoutLease(
          lease: lease,
          participantId: 'p1',
          sessionId: 's1',
          nowUtc: now.add(const Duration(minutes: 2)),
          highestObservedFencingToken: 8,
        ),
        LayoutLeaseDisposition.expired,
      );
      expect(
        classifyLayoutLease(
          lease: lease,
          participantId: 'p1',
          sessionId: 's1',
          nowUtc: now,
          highestObservedFencingToken: 9,
        ),
        LayoutLeaseDisposition.stale,
      );
    });

    test('validates request TTL and fencing token', () {
      expect(
        () => LayoutEditLeaseRequest(
          asset: asset,
          participantId: 'p',
          sessionId: 's',
          requestedTtl: Duration.zero,
        ).validated(),
        throwsArgumentError,
      );
    });
  });

  test('version publication event requires immediate lineage', () {
    final event = LayoutCollaborationChange(
      changeId: 'change-1',
      kind: LayoutCollaborationChangeKind.versionPublished,
      previousAsset: asset,
      asset: LayoutMetadataAssetReference(assetId: 'floor-a', version: 4),
      actorParticipantId: 'p1',
      actorSessionId: 's1',
      occurredAt: now,
      sourceRevision: 12,
      changedPartIds: ['part-a'],
    );
    expect(event.changedPartIds, ['part-a']);
    expect(
      () => LayoutCollaborationChange(
        changeId: 'bad',
        kind: LayoutCollaborationChangeKind.versionPublished,
        previousAsset: asset,
        asset: LayoutMetadataAssetReference(assetId: 'floor-a', version: 5),
        actorParticipantId: 'p1',
        actorSessionId: 's1',
        occurredAt: now,
        sourceRevision: 12,
      ),
      throwsArgumentError,
    );
  });

  test('conflict records expected and actual source revisions', () {
    final conflict = LayoutCollaborationConflict(
      expectedAsset: asset,
      actualAsset: LayoutMetadataAssetReference(assetId: 'floor-a', version: 4),
      expectedRevision: 12,
      actualRevision: 13,
      observedAt: now,
    ).validated();
    expect(conflict.actualRevision, 13);
  });
}

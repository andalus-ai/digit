import 'dart:async';

import 'package:alhambra_digit_collaboration/digit_collaboration.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 18, 8);
  final asset = LayoutMetadataAssetReference(assetId: 'floor', version: 2);
  final presence = LayoutEditorPresence(
    participantId: 'person',
    sessionId: 'session',
    displayName: 'Editor',
    lastSeenAt: now,
  );

  late _FakeGateway gateway;
  late LayoutCollaborationSession session;

  setUp(() {
    gateway = _FakeGateway();
    session = LayoutCollaborationSession(
      gateway: gateway,
      participantId: 'person',
      sessionId: 'session',
    );
  });

  tearDown(() async {
    await session.close();
    await gateway.dispose();
  });

  test('connect subscribes and loads the correct document snapshot', () async {
    final snapshot = await session.connect(documentId: 'doc', initialPresence: presence);
    expect(session.state, LayoutCollaborationConnectionState.connected);
    expect(snapshot.documentId, 'doc');
    expect(gateway.publishedPresence, 1);
  });

  test('rejects presence from a different participant session', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    final other = LayoutEditorPresence(
      participantId: 'other',
      sessionId: 'session',
      displayName: 'Other',
      lastSeenAt: now,
    );
    await expectLater(session.publishPresence(other), throwsArgumentError);
  });

  test('acquires, renews and releases a fenced lease', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    final lease = await session.acquireLease(
      asset: asset,
      requestedTtl: const Duration(minutes: 1),
      nowUtc: now,
    );
    expect(lease.fencingToken, 7);
    final renewed = await session.renewLease(
      asset: asset,
      requestedTtl: const Duration(minutes: 1),
      nowUtc: now,
    );
    expect(renewed.fencingToken, 7);
    expect(renewed.expiresAt, now.add(const Duration(minutes: 2)));
    await session.releaseLease(asset);
    expect(session.heldLeases, isEmpty);
    expect(gateway.releases, 1);
  });

  test('rejects renewal that changes fencing token', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    await session.acquireLease(
      asset: asset,
      requestedTtl: const Duration(minutes: 1),
      nowUtc: now,
    );
    gateway.renewWithNewToken = true;
    await expectLater(
      session.renewLease(
        asset: asset,
        requestedTtl: const Duration(minutes: 1),
        nowUtc: now,
      ),
      throwsStateError,
    );
    expect(session.heldLeases, isEmpty);
  });

  test('reconnect drops a lease whose fencing token changed remotely', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    await session.acquireLease(
      asset: asset,
      requestedTtl: const Duration(minutes: 1),
      nowUtc: now,
    );
    gateway.remoteToken = 8;
    await session.reconnect(nowUtc: now);
    expect(session.heldLeases, isEmpty);
    expect(session.state, LayoutCollaborationConnectionState.connected);
  });

  test('change notifications are deduplicated by change ID', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    final event = LayoutCollaborationChange(
      changeId: 'event-1',
      kind: LayoutCollaborationChangeKind.versionPublished,
      previousAsset: asset,
      asset: LayoutMetadataAssetReference(assetId: 'floor', version: 3),
      actorParticipantId: 'someone',
      actorSessionId: 'another-session',
      occurredAt: now,
      sourceRevision: 5,
    );
    final received = <LayoutCollaborationChange>[];
    final subscription = session.changes.listen(received.add);
    gateway.events.add(event);
    gateway.events.add(event);
    await Future<void>.delayed(Duration.zero);
    expect(received, hasLength(1));
    await subscription.cancel();
  });

  test('stream completion requires explicit reconnect', () async {
    await session.connect(documentId: 'doc', initialPresence: presence);
    await gateway.events.close();
    await Future<void>.delayed(Duration.zero);
    expect(session.state, LayoutCollaborationConnectionState.reconnectRequired);
    await session.reconnect(nowUtc: now);
    expect(session.state, LayoutCollaborationConnectionState.connected);
  });
}

final class _FakeGateway implements LayoutCollaborationGateway {
  final StreamController<LayoutCollaborationChange> events =
      StreamController<LayoutCollaborationChange>.broadcast();
  int publishedPresence = 0;
  int releases = 0;
  int remoteToken = 7;
  bool renewWithNewToken = false;
  LayoutEditLease? currentLease;

  @override
  Stream<LayoutCollaborationChange> watchChanges(String documentId) => events.stream;

  @override
  Future<LayoutPresenceSnapshot> loadPresence(String documentId) async =>
      LayoutPresenceSnapshot(
        documentId: documentId,
        capturedAt: DateTime.utc(2026, 12, 18, 8),
        participants: const [],
      );

  @override
  Future<void> publishPresence(String documentId, LayoutEditorPresence presence) async {
    publishedPresence++;
  }

  @override
  Future<LayoutEditLease?> acquireLease(LayoutEditLeaseRequest request) async {
    currentLease = LayoutEditLease(
      asset: request.asset,
      ownerParticipantId: request.participantId,
      ownerSessionId: request.sessionId,
      fencingToken: remoteToken,
      expiresAt: DateTime.utc(2026, 12, 18, 8).add(request.requestedTtl),
    );
    return currentLease;
  }

  @override
  Future<LayoutEditLease?> renewLease(
    LayoutEditLease current, {
    required Duration requestedTtl,
  }) async {
    currentLease = LayoutEditLease(
      asset: current.asset,
      ownerParticipantId: current.ownerParticipantId,
      ownerSessionId: current.ownerSessionId,
      fencingToken: renewWithNewToken ? current.fencingToken + 1 : current.fencingToken,
      expiresAt: current.expiresAt.add(requestedTtl),
    );
    return currentLease;
  }

  @override
  Future<void> releaseLease(LayoutEditLease lease) async {
    releases++;
    currentLease = null;
  }

  @override
  Future<LayoutEditLease?> readLease(LayoutMetadataAssetReference asset) async {
    final lease = currentLease;
    if (lease == null) return null;
    return LayoutEditLease(
      asset: lease.asset,
      ownerParticipantId: lease.ownerParticipantId,
      ownerSessionId: lease.ownerSessionId,
      fencingToken: remoteToken,
      expiresAt: lease.expiresAt,
    );
  }

  Future<void> dispose() async {
    if (!events.isClosed) await events.close();
  }
}

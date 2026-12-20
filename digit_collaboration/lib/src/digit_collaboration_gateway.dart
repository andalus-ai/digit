import 'dart:async';

import 'package:alhambra_layout_core/layout_core.dart';

import 'layout_collaboration_models.dart';

/// Host adapter boundary for realtime presence, lease coordination and change
/// notifications. Implementations own transport, authentication and tenancy.
abstract interface class LayoutCollaborationGateway {
  Stream<LayoutCollaborationChange> watchChanges(String documentId);
  Future<LayoutPresenceSnapshot> loadPresence(String documentId);
  Future<void> publishPresence(String documentId, LayoutEditorPresence presence);
  Future<LayoutEditLease?> acquireLease(LayoutEditLeaseRequest request);

  /// Must atomically verify owner/session and the current fencing token.
  Future<LayoutEditLease?> renewLease(
    LayoutEditLease currentLease, {
    required Duration requestedTtl,
  });

  /// Must atomically verify owner/session and fencing token before release.
  Future<void> releaseLease(LayoutEditLease lease);
  Future<LayoutEditLease?> readLease(LayoutMetadataAssetReference asset);
}

/// Lifecycle of one document collaboration connection.
enum LayoutCollaborationConnectionState {
  idle,
  connecting,
  connected,
  reconnectRequired,
  closed,
}

/// Coordinates one editor session over a host-provided gateway.
///
/// No timers or local clock are used. The host schedules renewals and supplies
/// authoritative UTC time. Reconnect subscribes before loading snapshots so
/// events arriving during snapshot refresh are not missed.
final class LayoutCollaborationSession {
  LayoutCollaborationSession({
    required LayoutCollaborationGateway gateway,
    required this.participantId,
    required this.sessionId,
    this.maxRememberedChangeIds = 512,
  }) : _gateway = gateway {
    if (participantId.trim().isEmpty || sessionId.trim().isEmpty) {
      throw ArgumentError('Participant and session IDs are required.');
    }
    if (maxRememberedChangeIds <= 0) {
      throw ArgumentError.value(maxRememberedChangeIds, 'maxRememberedChangeIds');
    }
  }

  final LayoutCollaborationGateway _gateway;
  final String participantId;
  final String sessionId;
  final int maxRememberedChangeIds;
  final Map<String, LayoutEditLease> _leases = {};
  final Set<String> _seenChangeIds = {};
  final List<String> _changeIdOrder = [];
  final _stateController =
      StreamController<LayoutCollaborationConnectionState>.broadcast();
  final _changeController =
      StreamController<LayoutCollaborationChange>.broadcast();

  StreamSubscription<LayoutCollaborationChange>? _subscription;
  LayoutCollaborationConnectionState _state =
      LayoutCollaborationConnectionState.idle;
  LayoutPresenceSnapshot? _presence;
  String? _documentId;

  LayoutCollaborationConnectionState get state => _state;
  LayoutPresenceSnapshot? get presence => _presence;
  Map<String, LayoutEditLease> get heldLeases => Map.unmodifiable(_leases);
  Stream<LayoutCollaborationConnectionState> get states => _stateController.stream;
  Stream<LayoutCollaborationChange> get changes => _changeController.stream;

  Future<LayoutPresenceSnapshot> connect({
    required String documentId,
    required LayoutEditorPresence initialPresence,
  }) async {
    _ensureNotClosed();
    if (_state != LayoutCollaborationConnectionState.idle) {
      throw StateError('Connect is only valid for an idle session.');
    }
    _validatePresenceIdentity(initialPresence);
    if (documentId.trim().isEmpty) {
      throw ArgumentError.value(documentId, 'documentId');
    }
    _documentId = documentId;
    _setState(LayoutCollaborationConnectionState.connecting);
    try {
      _subscribe();
      await _gateway.publishPresence(documentId, initialPresence);
      final snapshot = await _gateway.loadPresence(documentId);
      _acceptSnapshot(snapshot);
      _setState(LayoutCollaborationConnectionState.connected);
      return snapshot;
    } catch (_) {
      await _subscription?.cancel();
      _subscription = null;
      _setState(LayoutCollaborationConnectionState.reconnectRequired);
      rethrow;
    }
  }

  Future<LayoutPresenceSnapshot> refreshPresence() async {
    _ensureConnected();
    final snapshot = await _gateway.loadPresence(_documentId!);
    _acceptSnapshot(snapshot);
    return snapshot;
  }

  Future<void> publishPresence(LayoutEditorPresence presence) async {
    _ensureConnected();
    _validatePresenceIdentity(presence);
    await _gateway.publishPresence(_documentId!, presence);
  }

  Future<LayoutEditLease> acquireLease({
    required LayoutMetadataAssetReference asset,
    required Duration requestedTtl,
    required DateTime nowUtc,
  }) async {
    _ensureConnected();
    asset.validate();
    _requireUtc(nowUtc, 'nowUtc');
    final key = _assetKey(asset);
    if (_leases.containsKey(key)) {
      throw StateError('This session already tracks a lease for $key.');
    }
    final request = LayoutEditLeaseRequest(
      asset: asset,
      participantId: participantId,
      sessionId: sessionId,
      requestedTtl: requestedTtl,
    ).validated();
    final lease = await _gateway.acquireLease(request);
    if (lease == null) {
      throw StateError('The asset lease is owned by another editor.');
    }
    _validateOwnedLease(lease, asset, nowUtc);
    _leases[key] = lease;
    return lease;
  }

  Future<LayoutEditLease> renewLease({
    required LayoutMetadataAssetReference asset,
    required Duration requestedTtl,
    required DateTime nowUtc,
  }) async {
    _ensureConnected();
    _requireUtc(nowUtc, 'nowUtc');
    final key = _assetKey(asset);
    final current = _leases[key];
    if (current == null) {
      throw StateError('This session does not hold a lease for $key.');
    }
    if (!current.isActiveAt(nowUtc)) {
      _leases.remove(key);
      throw StateError('The local lease has expired; reacquire before editing.');
    }
    final renewed = await _gateway.renewLease(
      current,
      requestedTtl: requestedTtl,
    );
    if (renewed == null) {
      _leases.remove(key);
      throw StateError('Lease renewal was rejected by the host.');
    }
    _validateOwnedLease(renewed, asset, nowUtc);
    if (renewed.fencingToken != current.fencingToken ||
        !renewed.expiresAt.isAfter(current.expiresAt)) {
      _leases.remove(key);
      throw StateError('Renewal changed fencing ownership or did not extend expiry.');
    }
    _leases[key] = renewed;
    return renewed;
  }

  Future<void> releaseLease(LayoutMetadataAssetReference asset) async {
    _ensureNotClosed();
    final key = _assetKey(asset);
    final lease = _leases[key];
    if (lease == null) return;
    await _gateway.releaseLease(lease);
    _leases.remove(key);
  }

  /// Re-establishes the event stream and reloads presence plus every locally
  /// held lease. A lease is retained only if owner, asset version, fencing
  /// token and server expiry still match.
  Future<LayoutPresenceSnapshot> reconnect({
    required DateTime nowUtc,
  }) async {
    _ensureNotClosed();
    _requireUtc(nowUtc, 'nowUtc');
    final documentId = _documentId;
    if (documentId == null) {
      throw StateError('Connect must complete before reconnect.');
    }
    _setState(LayoutCollaborationConnectionState.connecting);
    await _subscription?.cancel();
    _subscription = null;
    try {
      _subscribe();
      final snapshot = await _gateway.loadPresence(documentId);
      _acceptSnapshot(snapshot);
      for (final entry in List<MapEntry<String, LayoutEditLease>>.of(_leases.entries)) {
        final current = entry.value;
        final authoritative = await _gateway.readLease(current.asset);
        if (authoritative == null ||
            !authoritative.isOwnedBy(participantId, sessionId) ||
            authoritative.fencingToken != current.fencingToken ||
            _assetKey(authoritative.asset) != entry.key ||
            !authoritative.isActiveAt(nowUtc)) {
          _leases.remove(entry.key);
        } else {
          _leases[entry.key] = authoritative;
        }
      }
      _setState(LayoutCollaborationConnectionState.connected);
      return snapshot;
    } catch (_) {
      await _subscription?.cancel();
      _subscription = null;
      _setState(LayoutCollaborationConnectionState.reconnectRequired);
      rethrow;
    }
  }

  /// Attempts all lease releases, then closes locally. If a release fails,
  /// that server lease expires naturally and the first error is rethrown.
  Future<void> close() async {
    if (_state == LayoutCollaborationConnectionState.closed) return;
    Object? firstError;
    for (final lease in List<LayoutEditLease>.of(_leases.values)) {
      try {
        await _gateway.releaseLease(lease);
        _leases.remove(_assetKey(lease.asset));
      } catch (error) {
        firstError ??= error;
      }
    }
    await _subscription?.cancel();
    _subscription = null;
    _leases.clear();
    _setState(LayoutCollaborationConnectionState.closed);
    await _stateController.close();
    await _changeController.close();
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, StackTrace.current);
    }
  }

  void _subscribe() {
    _subscription = _gateway.watchChanges(_documentId!).listen(
      _onChange,
      onError: (Object _, StackTrace __) {
        if (_state != LayoutCollaborationConnectionState.closed) {
          _setState(LayoutCollaborationConnectionState.reconnectRequired);
        }
      },
      onDone: () {
        if (_state != LayoutCollaborationConnectionState.closed) {
          _setState(LayoutCollaborationConnectionState.reconnectRequired);
        }
      },
      cancelOnError: false,
    );
  }

  void _onChange(LayoutCollaborationChange change) {
    if (_state == LayoutCollaborationConnectionState.closed ||
        !_seenChangeIds.add(change.changeId)) return;
    _changeIdOrder.add(change.changeId);
    if (_changeIdOrder.length > maxRememberedChangeIds) {
      _seenChangeIds.remove(_changeIdOrder.removeAt(0));
    }
    _changeController.add(change);
  }

  void _acceptSnapshot(LayoutPresenceSnapshot snapshot) {
    if (snapshot.documentId != _documentId) {
      throw StateError('Gateway returned presence for another document.');
    }
    _presence = snapshot;
  }

  void _validatePresenceIdentity(LayoutEditorPresence presence) {
    if (presence.participantId != participantId ||
        presence.sessionId != sessionId) {
      throw ArgumentError('Presence identity must match this session.');
    }
  }

  void _validateOwnedLease(
    LayoutEditLease lease,
    LayoutMetadataAssetReference asset,
    DateTime nowUtc,
  ) {
    lease.validated();
    if (_assetKey(lease.asset) != _assetKey(asset) ||
        !lease.isOwnedBy(participantId, sessionId) ||
        !lease.isActiveAt(nowUtc)) {
      throw StateError('Gateway returned a lease not owned by this active session.');
    }
  }

  void _ensureConnected() {
    _ensureNotClosed();
    if (_state != LayoutCollaborationConnectionState.connected) {
      throw StateError('Collaboration session is not connected.');
    }
  }

  void _ensureNotClosed() {
    if (_state == LayoutCollaborationConnectionState.closed) {
      throw StateError('Collaboration session is closed.');
    }
  }

  void _setState(LayoutCollaborationConnectionState next) {
    _state = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  static String _assetKey(LayoutMetadataAssetReference asset) =>
      '${asset.assetId}@${asset.version}';

  static void _requireUtc(DateTime value, String name) {
    if (!value.isUtc) throw ArgumentError('$name must be UTC.');
  }
}

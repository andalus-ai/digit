# Alhambra Layout Collaboration

Optional pure-Dart, transport-neutral collaboration contracts for layout hosts.

## Contracts

- `LayoutEditorPresence` and `LayoutPresenceSnapshot`: ephemeral participant/session presence, optional cursor, selected editor-node IDs and active immutable asset reference.
- `LayoutEditLease` and `LayoutEditLeaseRequest`: version-scoped edit ownership with expiry and a monotonically increasing fencing token.
- `classifyLayoutLease`: deterministic ownership/expiry/staleness classification using caller-supplied UTC time and highest observed fencing token.
- `LayoutCollaborationChange`: small version-publication or lease-change notification envelope. Consumers reload authoritative state; events are not document replication.
- `LayoutCollaborationConflict`: expected/actual asset references and host revisions for explicit conflict UX.

## Host responsibilities

This package deliberately has no network, timer, database, auth, Flutter, provider or storage dependency. The host must provide authenticated transport and presence TTL, server-authoritative UTC time, atomic lease acquisition/renewal/release, monotonic fencing-token allocation, tenant/workspace authorization, permission checks, rate limiting, privacy controls, event ordering/deduplication, durable version publication and audit.

A lease expiry alone is not sufficient to authorize a write. Every publication must validate the current lease and fencing token atomically with the existing optimistic asset reference/revision checks from `LayoutCompositeEditSession` and the catalog validation/publication plan from `LayoutCompositePublication`. Never treat a client-side presence snapshot or lease classification as authorization.

Presence and change notifications are hints. On reconnect, gap detection or a version event, reload the authorized catalog and compare the immutable asset reference/revision. Do not replay notifications as authoritative document mutations or silently rebase a stale draft.

The collaboration layer does not replace M36 edit transactions, M37 draft recovery/publication, the asset library version store or host persistence. It defines coordination data only.

## Runtime adapter (M40)

Implement `LayoutCollaborationGateway` in the application/domain host using its authorized realtime transport and persistence APIs. Create one `LayoutCollaborationSession` per active document/editor session:

- `connect` subscribes to change notifications, publishes initial presence and loads the authoritative presence snapshot.
- `publishPresence` and `refreshPresence` update/reload ephemeral participant state.
- `acquireLease`, `renewLease` and `releaseLease` coordinate one exact immutable asset version. Renewal must preserve the fencing token and extend expiry.
- `reconnect` subscribes before snapshot reload and revalidates all locally held leases against the authoritative gateway. A dropped lease means editing/publication must stop until ownership is reacquired.
- `changes` emits deduplicated notifications. Consumers reload authoritative catalog/version state; they must not apply notifications as document patches.
- `close` attempts to release tracked leases and then shuts down local streams.

The host schedules renewal and reconnect attempts and supplies server-authoritative UTC timestamps. No timers or local clock are hidden in this package. A gateway must atomically enforce identity, tenant/workspace scope, permissions and fencing tokens on every lease operation and again in the durable publication transaction. Integrate that check with M36 optimistic revision validation and M37 catalog validation plus M39 prepare/complete/abort publication; a client-side lease is never sufficient authorization.

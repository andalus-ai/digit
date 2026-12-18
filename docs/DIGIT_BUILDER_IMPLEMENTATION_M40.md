# Layout Builder M40 — Collaboration Runtime Adapter

## Goal

Connect M38's transport-neutral collaboration records to host-provided realtime services without coupling the editor, asset model or collaboration contracts to a vendor.

## Delivered

- `LayoutCollaborationGateway`: host adapter interface for presence snapshots, change streams and atomic edit-lease lifecycle.
- `LayoutCollaborationSession`: per-document session lifecycle with connect, presence refresh/publish, acquire/renew/release, reconnect recovery and close.
- Duplicate change-ID suppression with bounded in-memory retention.
- Reconnect subscribes to the change stream before refreshing presence, then revalidates each held lease against authoritative host state.
- Lease renewal rejects changed fencing ownership or non-extending expiry; reconnect drops leases whose owner/token/asset/expiry no longer match.
- Package tests use an in-memory fake gateway.

## Consistency rules

1. Host implementations must make lease acquire/renew/release and read operations authoritative and atomic.
2. The gateway must enforce authentication, tenant/workspace scope, permissions, server time, fencing-token monotonicity and publication-time token checks.
3. The session never treats a lease as authorization. The publishing transaction must still validate the token with M36 source revision and M37 catalog validation and M39 durable publication.
4. Presence and events remain hints. On reconnect the host reloads authoritative presence/catalog state; the session does not replay changes as document mutations.
5. The caller schedules renewals and supplies authoritative UTC time. No timer or wall clock is embedded.
6. Stream failure transitions to `reconnectRequired`; the host explicitly calls reconnect with trusted server time.
7. Close attempts to release tracked leases. Failed releases are left to expire on the server and the first release error is surfaced after local shutdown.

## Non-goals

No concrete WebSocket/Firebase/Supabase implementation, database schema, UI presence overlay, automatic rebase, CRDT/OT, offline merge or authorization bypass.

## Validation status

Tests are authored. Dart format, dependency resolution, analyzer and test execution were not run in this GitHub-only editing session.

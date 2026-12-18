# Layout Builder Implementation M39 — Durable Composite Publication Boundary

## Finding

The existing M37 publication preparation validated a prospective exact-version
shape catalog but called `session.commit` before the host had persisted the
asset metadata, immutable payload and catalog pointer. A later host transaction
failure therefore left the in-memory edit session marked committed even though
durable publication had not succeeded. That made retry/recovery semantics
ambiguous.

## Change

- Add an explicit `prepared` edit-session state.
- `prepareCommit` validates source reference, optimistic revision and
  immediate-next version, then locks the exact candidate without consuming it.
- `LayoutCompositePublication.prepare` performs all prospective-catalog
  validation before entering the prepared state.
- `LayoutCompositePublicationPlan.complete()` marks the session committed only
  after the host confirms durable publication.
- `LayoutCompositePublicationPlan.abort()` returns a failed/rolled-back
  publication to the same unchanged open draft for retry.
- Keep `session.commit` as a convenience for in-memory-only callers.

## Host transaction contract

The host still owns the actual transaction. It must atomically re-check the
expected source reference/revision, append the next immutable metadata version
through the existing asset-library lifecycle, persist the shape payload, and
publish the catalog/version pointer. It calls `complete` after successful
commit, or `abort` after rollback. The Flutter editor does not acquire a
database dependency or become a persistence service.

A process crash after durable commit but before in-memory completion is
reconciled by reloading authoritative persisted state. Hosts must use
idempotency keys and transaction isolation; they must not replay a stale
in-memory plan after restart.

## Regression coverage

- A successful plan locks the session until explicit completion.
- A failed host transaction can abort and retry the unchanged candidate.
- Prepared sessions reject edits and cancellation.
- Completion and abort are single-use transitions.
- Existing stale-revision, missing-dependency, mismatched-base and duplicate
  next-version cases continue to leave the session open before preparation.

## Validation status

Tests are authored but have not been executed in this environment. Dart
formatting, analyzer and Flutter package tests must be run in the repository
checkout/CI before treating the change as verified.

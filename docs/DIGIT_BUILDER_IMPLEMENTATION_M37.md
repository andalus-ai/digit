# Layout Builder M37 — Composite draft recovery and atomic publication

## Goal

Complete the M36 editing lifecycle with portable draft recovery and a
host-facing publication preparation contract. The milestone keeps durable
storage and atomic transactions outside the optional shape editor package.

## Checkpoint contract

`LayoutCompositeDraftCheckpoint` captures:
- exact base composite asset ID/version;
- original immutable base definition;
- latest immutable candidate definition;
- host optimistic revision;
- UTC creation timestamp.

Both definitions are encoded through the existing versioned
`LayoutShapeAssetCodec`. The checkpoint envelope has its own schema/version
and contains no binary payloads, credentials, signed URLs, storage paths or
tenant claims. Stable part IDs are required. A restored checkpoint recreates
an open edit session with the original base intact and candidate as preview.

The host stores checkpoints using its authorized draft persistence. It owns
encryption, tenant/workspace scope, retention, access control, recovery UX and
cleanup. Restoring does not bypass optimistic concurrency.

## Publication preparation

`LayoutCompositePublication.prepare` receives:
- an open M36 edit session;
- the latest authorized `LayoutShapeCatalogSnapshot`;
- current base asset reference and host revision;
- a host-allocated immediate next version reference.

It checks that the exact base version is present and the next version is not
already present. It constructs and validates a prospective catalog containing
the candidate as a new immutable composite version. This invokes the existing
catalog rules for stable part IDs, exact child asset-version pins, missing
dependencies, cycles, dependency depth, part count and command limits.

Only after prospective-catalog validation does it call the M36 commit. A
catalog validation failure or optimistic conflict leaves the session open.
The returned `LayoutCompositePublicationPlan` contains the immutable commit,
expected base reference/revision and prospective catalog snapshot.

## Atomicity boundary

The plan is not a database transaction and does not publish anything. The
host must perform one serialized transaction that:
1. Re-checks expected base asset ID/version and optimistic revision.
2. Confirms the next version is still available.
3. Persists immutable shape payload and metadata using the existing
   `LayoutLibraryAsset.addVersion` lifecycle.
4. Publishes the new catalog/version pointer.
5. Records audit and idempotency outcome.

If the host cannot atomically commit all relevant records, it must use an
outbox/saga with explicit pending/active states and reconciliation. It must
not expose a partially persisted version or point the active catalog at
missing bytes. Retrying the same request must be idempotent.

## Historical integrity

Existing layout documents and composites continue to reference exact asset
versions. Publishing a new composite does not rewrite its parent or child
versions. Hosts retain historical child versions while referenced and never
substitute a latest version for an unavailable pinned dependency.

## Security and ownership

Hosts own authorization, tenant/workspace isolation, checkpoint encryption,
storage, retention, cleanup, audit, idempotency, transaction isolation,
concurrent-writer serialization and recovery UX. Checkpoints are untrusted
input on restore and must be decoded/validated before use. The host must also
authorize the base and every child dependency before catalog preparation.

## Explicit non-goals

- No database, file picker, autosave timer, cloud sync or background worker.
- No built-in tenant identity or authorization claims in checkpoint data.
- No cross-store transaction implementation in shared Dart packages.
- No automatic rebase or merge of stale drafts.
- No version store separate from `LayoutLibraryAsset`.
- No rewriting of historical layout or composite references.

## Verification

Tests are authored for checkpoint round-trip and recovery, base/candidate
separation, malformed checkpoint rejection, prospective catalog validation,
missing child dependencies, stale revision rejection, missing base and
duplicate next-version rejection. They have not been executed in this
environment; pinned Dart/Flutter formatting, dependency resolution, analysis
and package tests remain required.

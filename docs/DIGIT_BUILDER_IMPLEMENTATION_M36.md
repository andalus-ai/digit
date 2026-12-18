# Layout Builder M36 — Composite edit transactions and version lineage

## Goal

Make editing a published composite safe and predictable before adding multi-user
collaboration or consumer integration. M36 adds a small, framework-neutral
transaction contract to the existing optional shape editor package.

## Existing ownership reused

- Composite definitions and stable part IDs remain owned by
  `alhambra_digit_shape`.
- Immutable asset version sequencing remains owned by
  `alhambra_digit_asset_library` and `LayoutLibraryAsset.addVersion`.
- The shared Flutter canvas and part workflow remain in
  `alhambra_digit_shape_editor`.
- M36 adds no database, network, provider, storage, collaboration or second
  version repository.

## Transaction lifecycle

1. **Open** with an immutable base definition and host optimistic revision.
   Stable part IDs are mandatory.
2. **Preview** by replacing the session's transient immutable candidate.
   Candidate references must still identify the exact base version.
3. **Commit** after the host checks current asset reference and revision.
   The host supplies the immediate next version reference.
4. **Cancel** to discard the transient draft without changing the source.

The session can commit or cancel only once. Preview updates do not increment
durable revision counters and must not create persistence writes or undo steps.

## Conflict model

A commit is rejected when either:
- the current asset ID/version differs from the session base; or
- the host optimistic revision differs from the session base revision.

The conflict includes expected and actual references/revisions. M36 does not
attempt automatic merge. The host reloads current state and chooses whether to
rebase, discard or ask the user to resolve the conflict.

## Version lineage

A successful result contains:
- the immutable candidate definition pinned to the host-provided next version;
- a single-parent lineage edge from the exact source version;
- the source host revision used by the transaction.

The edge requires the same asset ID and the immediately preceding version.
This is a lightweight lineage contract, not a persisted version graph. The
existing asset library remains the version store and host persistence remains
authoritative.

## Identity and validation

- Existing stable composite part IDs must survive transforms, reorder and
  candidate replacement.
- Child shape references remain exact immutable asset ID/version pins.
- Candidate definitions are validated before becoming the preview.
- The session never generates part IDs or asset version numbers.
- A draft cannot change its asset reference before commit.

## Host responsibilities

Hosts own globally unique IDs, optimistic revision allocation, persistence
transactions, authorization, tenant/workspace scope, catalog/dependency
validation, audit, durable undo/redo, recovery, publication and retention.
Hosts must serialize concurrent publication against the same asset/revision.

## Explicit non-goals

- No automatic merge/rebase or CRDT.
- No multi-user presence, locks or collaborative editing transport.
- No durable draft storage or crash recovery implementation.
- No duplicate asset-library version store.
- No change to the canonical layout document or shape codec schema.

## Verification

The package test suite covers isolated preview, immutable source preservation,
successful next-version commit, stale asset/revision conflicts, invalid
publication references, cancellation and lineage validation. These tests are
authored in this milestone; they must be run with the repository's pinned
Flutter/Dart toolchain before treating the implementation as verified.

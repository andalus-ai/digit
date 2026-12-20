# Shared layout implementation M7

**Status:** immutable editing contract and local history boundary added; runtime verification pending.
**Base:** M6 semantic-view branch.
**Scope:** domain-neutral in-memory document operations; no persistence or UI migration.

## Implemented

- Adds immutable `LayoutDocument` and `LayoutNode` contracts.
- Enforces unique, nonblank editor-node IDs and valid geometry.
- Provides atomic add, update, remove, duplicate and reorder operations.
- Every changed document operation creates a new document and increments its
  in-memory revision. No-op reorder returns the same instance.
- Keeps editor-node ID separate from optional `domainEntityId`.
- Duplicate creates a new editor-node ID and intentionally clears the domain
  entity reference, preventing accidental duplication of a real table/product/
  widget record.
- Preserves extension-owned JSON properties through defensive copies.
- Adds `LayoutDocumentHistory` as a local snapshot-based undo/redo boundary.
  Undo and redo restore document content while keeping revisions monotonic.
- A new commit after undo clears the redo branch.

## Deliberate limits

- This is an in-memory contract, not a persisted canonical schema or migration.
- Revision numbers are local document-operation counters, not server concurrency
  tokens, audit sequence numbers or distributed version vectors.
- History is local editor-session undo/redo, not durable audit or collaboration.
- The core does not generate IDs, authorize operations, persist changes, merge
  concurrent edits, validate domain placement, or bind domain entities.
- Hosts must supply stable IDs, persistence adapters, server-side revision
  checks and domain-specific validation.
- Component `kind` remains an open namespaced string; extension payloads remain
  opaque to the core.

## Validation

Tests are authored for immutable operations, stable identity, duplicate
semantics, unique IDs, defensive properties, history branching and monotonic
revisions. Tests have not been run in this environment. Dart format, dependency
resolution, analysis and package tests remain required in the owning checkout.

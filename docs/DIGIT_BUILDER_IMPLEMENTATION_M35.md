# Layout Builder M35 — Stable Composite Part Identity

## Goal

Replace transient part-position identity with durable IDs so selection and
editing survive reorder and immutable definition replacement. Preserve the
existing composite model, exact child asset-version pins, shared canvas and
host-owned persistence boundary.

## Data model

- `LayoutShapePart.partId` is optional only for legacy or pre-normalization
  in-memory data.
- `LayoutCompositeShapeDefinition.validated()` rejects blank and duplicate
  supplied IDs.
- `withStablePartIds(idFactory:)` is the explicit normalization boundary.
  Hosts should use UUID/ULID-style IDs for newly authored parts.
- `legacyPartId(index)` produces a deterministic migration ID scoped to the
  composite asset ID/version and original index. It is a compatibility
  fallback, not a distributed ID generator.

## Serialization migration

Shape asset schema v2 writes a nonblank `partId` for every composite part.
The decoder accepts v1 and v2:

- v1: derive `legacy:<compositeAssetId>@<compositeVersion>:<originalIndex>`
  deterministically from the original serialized order.
- v2: require `partId` and validate uniqueness.
- Encoding always emits v2. Path-shape payload semantics are unchanged.

A v1 payload is never rewritten in place by the decoder. Migration occurs in
memory; the host persists the v2 encoding only through its normal versioned
asset publication/transaction boundary.

## Editing and selection

- `LayoutCompositePartSelection` stores stable part IDs, validates the owning
  composite asset ID/version and resolves current positions by ID.
- Selection survives reorder and immutable edits within the same composite
  asset version. It is invalid when the asset version changes or a selected
  part is removed.
- The hierarchy uses part IDs for keys and selection.
- The inspector retains selection by ID across reorder, and resets it when
  the composite asset version changes.
- The shared-canvas adapter emits both legacy index and stable-ID selection
  callbacks.
- Update, move, resize, rotate, reorder, align, distribute and direct pointer
  gestures preserve IDs. Duplicate/paste require host-generated fresh IDs and
  retain exact child asset ID/version references.
- Catalog snapshots reject composites that have not been normalized to stable
  part IDs. This prevents unstable in-memory definitions from entering the
  published renderer/editor catalog.

## Ownership and compatibility

Part IDs are not editor node IDs, child asset IDs, table/seat IDs or domain
entity IDs. They are scoped to the immutable composite asset version.
Hosts own globally unique ID generation, publication/version allocation,
persistence, authorization, tenant scope, undo/redo and audit. Existing M34
index-facing callbacks remain available as compatibility surfaces; new
integrations should use stable part IDs.

## Tests authored

- v1 deterministic migration and repeat-decode identity.
- v2 round-trip, missing ID and duplicate ID rejection.
- Selection persistence across reorder and subsequent edits.
- Unique IDs for duplicate/paste operations.
- ID preservation through align and direct pointer transforms.
- Inspector selection persistence across reorder.

## Validation status

Tests are authored but have not been executed in this environment. Run Dart
format, dependency resolution, analysis, pure-Dart tests and Flutter widget
tests in the owning Flutter workspace before marking this milestone complete.

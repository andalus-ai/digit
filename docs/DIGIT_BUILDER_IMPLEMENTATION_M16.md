# Layout Builder M16 — Layer Management

## Goal

Add reusable 2D layer management without coupling the shared editor to Restaurant, POS or Dashboard semantics.

## Delivered

- Add immutable `isVisible` and `isLocked` flags to `LayoutNode`; defaults preserve existing callers and legacy payload interpretation.
- Include both flags in node copy, equality and hash semantics.
- Duplicate visual nodes as visible and unlocked, with a fresh editor ID and no domain-entity binding.
- Add an atomic `LayoutDocument.reorderNodes` operation that accepts only an exact permutation and creates at most one revision.
- Add a Flutter layer panel with draw-order listing, drag reorder, visibility toggles and lock toggles.
- Hidden nodes are not painted or hit-tested. Locked nodes remain visible but are excluded from direct selection and geometry editing.
- Layer metadata and reordering flow through immutable document updates and the existing host callback/history boundary.
- Add pure-Dart and widget tests for metadata, atomic reorder, visibility and locking.

## Persistence boundary

The new visibility/lock fields are part of the in-memory editing contract only. M5's legacy codec remains a lossless raw-payload passthrough and does not synthesize or round-trip these new fields. Do not claim that the flags survive legacy export/import. A versioned canonical layout schema and migration/compatibility plan must be defined before durable layer metadata is enabled for existing consumer payloads.

## Invariants

- Hidden/locked nodes are retained; no domain records are deleted or rebound.
- Visibility and locking are editor/document presentation metadata, not authorization, occupancy or operational status.
- Reordering is one atomic document revision, independent of layer count.
- Node IDs and domain entity references remain stable.
- Layer order follows document node order; painter renders forward and hit-testing resolves from the topmost end.

## Deferred

- Human-authored layer names, folders/groups and bulk operations.
- Background/image layers, opacity, asset upload/import/export and asset reference lifecycle.
- 3D scene/layer management and realtime camera/AI overlays.
- Domain-specific physical constraints remain Restaurant-owned.

## Validation

Tests are authored but not executed in a Flutter/Dart-enabled checkout. Run formatting, dependency resolution, analysis and tests for `digit_core`, `digit_editor_core` and `digit_editor` in the owning Flutter 3.50.1 stable checkout before merge.

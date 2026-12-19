# Studio ↔ Shared Editor Integration Contract (D2d)

## Status

Studio has a lossless document bridge, a domain-renderer adapter, a paired editor-session primitive and a Studio-owned shared-canvas composition adapter, but it has **not** switched its production screen to the shared canvas. The current Studio screen still composes the legacy `LayoutCanvas`. Keep that path intact until responsive composition and interaction parity work is implemented and characterized.

## Ownership map

| Concern | Owner after migration | Notes |
|---|---|---|
| Pointer routing, selection, pan/zoom, drag, resize, rotation, snapping, arrange | `digit_editor` | One canvas and one gesture arena. |
| Canonical spatial nodes, geometry, transforms and document revisions | `digit_core` | Domain-neutral; no Studio status or workflow. |
| Legacy Studio JSON and Studio-only fields | Studio adapter + sidecar | Preserve `domainType`, canvas/grid, hierarchy, status and unknown fields. |
| Palette, domain presets and generators | Studio/domain extension | Continue creating domain-typed nodes through host commands. |
| Domain asset renderers | Studio/domain presentation adapter | Adapt `DomainPreset` definitions to `LayoutComponentRegistry`; never add domain catalogs to Core/editor. |
| Inspector | Studio/domain extension | Edits generic geometry through shared editor commands; domain properties remain extension-owned. |
| Operation mode/status overlays | Studio host | Read-only over spatial geometry; live status must not enter design-time history. |
| Persistence, repository, authorization and tenant scope | Studio host | Shared editor emits immutable changes; host persists them. |

## Current implementation facts

- `StudioScreen` currently creates and renders legacy `LayoutCanvas` in a fixed `Row` with optional palette, inspector and operation panel.
- `StudioController` owns selection, history, snapping, element mutations, generators, JSON import/export and repository persistence.
- `digit_editor` exports `LayoutEditorCanvas`, generic document interactions, rotation, renderer registry and extension gesture capture.
- PR #13 introduced the Studio/Core adapter; PR #16 introduced `DigitStudioEditorBridge`, including `openJson` for lossless raw persisted JSON input.
- `DigitStudioRendererRegistry.forPreset` adapts the Studio domain catalog to shared editor renderer callbacks. It paints shape, design-time color and node label only. It intentionally does not read or paint operational status.\n- `DigitStudioEditorSession` pairs the Core document with its Studio sidecar and one `DigitDocumentHistory`; it validates expected revisions and document identity, and keeps the sidecar aligned through commit/undo/redo. It is not yet wired into `StudioController` or the production screen.\n- `DigitStudioSharedEditor` is a Studio presentation adapter that composes the paired session, preset renderer registry and `LayoutEditorCanvas` in host-managed history mode. It keeps selection controlled by the embedding host and notifies the host after each commit/undo/redo.
- The adapter converts Studio metre coordinates to Core logical units with an explicit 1:1 compatibility policy. It retains Studio-only metadata in a sidecar.

## History ownership contract

`LayoutEditorCanvas` exposes `LayoutEditorHistoryMode`:

- `selfManaged` is the default compatibility mode. The canvas owns local history and its toolbar undo/redo actions.
- `hostManaged` disables the canvas history stack. The host supplies `canUndo`/`canRedo` and undo/redo request callbacks; the canvas emits completed immutable edits through `onDocumentChanged` exactly once.

In host-managed mode, the host validates the base revision and stable document identity, commits the new Core document with its Studio sidecar in `DigitStudioEditorSession`, and echoes the accepted snapshot to the canvas. Pointer previews never reach the host commit callback. The canvas does not own persistence, sidecar data, tenant scope or runtime status. Standalone consumers retain the default self-managed behavior.

## Migration sequence

### D2d.0 — Document bridge (merged)

- Pair the Core document with the Studio sidecar for the full editing session.
- Support typed schema input and lossless raw JSON input.
- Reject document identity changes at the bridge boundary.
- Keep repository persistence and operational status host-owned.

### D2d.1 — Domain renderer adapter (merged in PR #18)

- Adapt each `ElementTypeDef` from a selected `DomainPreset` into an immutable shared editor renderer registry.
- Support shape, palette color and optional label rendering.
- Allow host color overrides without mutating domain presets.
- Keep unknown kinds on the shared editor fallback renderer.
- Keep operational status, freshness and runtime telemetry outside design-time renderers.

### D2d.2 — Define a host-facing editor session

Create a Studio-owned session/controller adapter that holds the paired `DigitStudioDocument` snapshot and command dispatch. It must not copy Core nodes into a second mutable model. Keep repository persistence and legacy JSON import/export in Studio.

Required invariants:
- The Core document ID remains stable across edits.
- Editor node IDs remain stable; domain entity IDs and asset IDs are never regenerated by geometry operations.
- A completed canvas operation yields one immutable Core document update and one host history/persistence transaction.
- Preview callbacks are transient and never create undo entries.
- Sidecar metadata follows stable node IDs through edits, reorder and deletion; newly created nodes receive explicit host defaults.
- A document replacement must replace the Core snapshot and sidecar atomically.

### D2d.3 — Host-managed shared editor history\n\n- Keep `LayoutEditorCanvas` self-managed by default for standalone consumers.\n- Allow hosts to disable canvas-owned history and delegate undo/redo to one authoritative session.\n- Emit one completed document change per operation; keep pointer previews transient.\n\n### D2d.4 — Studio shared-canvas composition (adapter implemented)\n\n- Compose `DigitStudioEditorSession`, `DigitStudioRendererRegistry` and `LayoutEditorCanvas` in the Studio presentation package.\n- Keep selection controlled by the embedding host and domain status outside design-time renderers.\n- Use the captured session revision to reject stale edits; notify the host after commit/undo/redo.\n- Keep the production screen on the legacy canvas until responsive and parity tests pass.\n\n### D2d.5 — Map existing Studio commands

| Existing Studio capability | Shared-editor integration |
|---|---|
| Add from palette | Host resolves the domain kind/default geometry, then inserts a Core node through the shared document API. |
| Select/multi-select | Shared editor session state; do not mirror as a second independent selection model. |
| Drag/move and snapping | Shared canvas; one commit on gesture completion. |
| Resize/rotate | Shared canvas generic transforms; extension-specific image/presentation data is preserved. |
| Align/distribute/z-order/layers | Shared editor commands where semantics match; preserve Studio legacy ordering in adapter serialization. |
| Rename/delete/duplicate | Shared generic commands with host policy for domain bindings and generated IDs. |
| Undo/redo | One authoritative history for geometry/document edits; keep operation telemetry outside this history. |
| Generator | Studio generator emits domain-aware node additions/updates, then commits through the same host command boundary. |
| Status simulation/live feed | Studio runtime projection only; never mutate Core design-time document history. |

### D2d.6 — Responsive host composition

- Compact phones: canvas is the primary surface; palette and inspector open as bottom sheets or focused full-screen panels; operation details use a sheet/list rather than a permanent side rail.
- Tablets: canvas remains primary with collapsible side panels and touch-friendly controls.
- Desktop/web: persistent palette and inspector panes around the shared canvas; keyboard shortcuts remain available.
- Use the same shared canvas and command model at every breakpoint. Responsive layout must not change world geometry or serialized units.
- Avoid creating nested gesture detectors around the shared canvas. Extension gestures must use the editor's gesture-capture API.

### D2d.7 — Rollout and removal criteria

1. Add tests proving controlled mode has no private history/undo path and emits exactly one completed command per edit.
2. Add widget tests for compact, medium and wide composition.
3. Add interaction tests for add, select, multi-select, move, resize, rotate, delete, duplicate, undo/redo and save/load.
4. Add round-trip fixtures for root metadata, hierarchy, statuses, unknown fields, visibility/locking, properties and stable IDs.
5. Run Studio and Core CI with formatter, analyzer and tests green.
6. Compare old and new editor behavior on representative Restaurant, Warehouse, Factory and Parking fixtures.
7. Only then switch the default Studio screen to the shared editor. Retain the old canvas as a compatibility fallback until migration evidence supports removal in a separate PR.

## Explicit non-goals

- Do not migrate Studio operational status into Core node properties.
- Do not put domain generators, palette definitions, inspectors or repository persistence inside `digit_editor`.
- Do not introduce a second selection, gesture, snapping or undo engine.
- Do not delete `LayoutSchema`, `LayoutElement` or legacy JSON support in this milestone.
- Do not silently reinterpret metres as another physical unit.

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
- `DigitStudioRendererRegistry.forPreset` adapts the Studio domain catalog to shared editor renderer callbacks. It paints shape, design-time color and node label only. It intentionally does not read or paint operational status.
- `DigitStudioEditorSession` pairs the Core document with its Studio sidecar and one `DigitDocumentHistory`; it validates expected revisions and document identity, and keeps the sidecar aligned through commit/undo/redo.
- `DigitStudioHostController` (PR #35, validation pending) keeps that session private behind explicit commit/undo/redo/replacement methods. Its `LayoutSchema` is a read-only compatibility projection; selection, mode and snap preferences are transient UI state. It is opt-in and is not wired into `StudioController` or the production canvas.
- `DigitStudioEditorSession` pairs the Core document with its Studio sidecar and one `DigitDocumentHistory`; it validates expected revisions and document identity, and keeps the sidecar aligned through commit/undo/redo. It is not yet wired into `StudioController` or the production screen.
- `DigitStudioSharedEditor` is a Studio presentation adapter that composes the paired session, preset renderer registry and `LayoutEditorCanvas` in host-managed history mode. It keeps selection controlled by the embedding host and notifies the host after each commit/undo/redo.
- The adapter converts Studio metre coordinates to Core logical units with an explicit 1:1 compatibility policy. It retains Studio-only metadata in a sidecar.

## History ownership contract

`LayoutEditorCanvas` exposes `LayoutEditorHistoryMode`:

- `selfManaged` is the default compatibility mode. The canvas owns local history and its toolbar undo/redo actions.
- `hostManaged` disables the canvas history stack. The host supplies `canUndo`/`canRedo` and undo/redo request callbacks; the canvas emits completed immutable edits through `onDocumentChanged` exactly once.

In host-managed mode, the host validates the base revision and stable document identity, commits the new Core document with its Studio sidecar in `DigitStudioEditorSession`, and echoes the accepted snapshot to the canvas. Pointer previews never reach the host commit callback. The canvas does not own persistence, sidecar data, tenant scope or runtime status. Standalone consumers retain the default self-managed behavior.

## Migration sequence

The command and history inventory is maintained in [Studio Command Ownership Audit](studio-command-ownership-audit.md). The audit is the D2d.4a migration contract; it does not claim that the production controller has migrated.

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

### D2d.2 — Host-facing editor session (implemented in PR #20)

`DigitStudioEditorSession` holds the paired `DigitStudioDocument` snapshot and Core history. It does not own selection, viewport, persistence or runtime status. Keep repository persistence and legacy JSON import/export in Studio.

Required invariants:
- The Core document ID remains stable across edits.
- Editor node IDs remain stable; domain entity IDs and asset IDs are never regenerated by geometry operations.
- A completed canvas operation yields one immutable Core document update and one host history/persistence transaction.
- Preview callbacks are transient and never create undo entries.
- Sidecar metadata follows stable node IDs through edits, reorder and deletion; newly created nodes receive explicit host defaults.
- A document replacement must replace the Core snapshot and sidecar atomically.

### D2d.3 — Controlled shared-editor history (merged in PR #22)

- Keep standalone/self-managed mode as the default compatibility behavior.
- In host-controlled mode, do not instantiate a private `LayoutDocumentHistory` and do not show local undo/redo controls.
- Emit one immutable document update after each completed pointer operation or discrete document command; never emit transient move/resize previews as commits.
- Leave undo/redo shortcuts unhandled so the host can route them to its authoritative session.
- Keep selection, viewport, gesture routing and renderer registry inside the shared editor; keep persistence, sidecar metadata and runtime state in the host.
- Verify self-managed behavior remains unchanged and host-controlled operations produce exactly one callback per completed edit.

### D2d.4 — Map existing Studio commands (next implementation milestone)

The current production path is still `StudioController` + `LayoutCanvas`: the controller mutates `LayoutSchema` and owns a separate legacy undo/redo stack. The paired session and host-controlled canvas are implemented, but they are not yet composed. Do not simply replace the canvas widget: doing so would leave palette, inspector, generators, save/load and toolbar undo/redo mutating the legacy controller while the shared canvas mutates Core.

Deliver D2d.4 as small, testable slices. Each slice must keep the session snapshot and Studio sidecar atomic and must not permit both history stacks to record the same edit:

1. **D2d.4a — session-backed Studio document state:** make one host controller expose the paired session as the source of truth; define explicit schema/sidecar projection and a controlled replacement path. Preserve raw unknown JSON fields.
2. **D2d.4b — geometry and selection:** mount the shared canvas in an opt-in Studio route; connect selection and completed move/resize/rotate callbacks to the session; verify exactly one history entry per gesture.
3. **D2d.4c — palette and inspector:** route insertion and geometry edits through Core document operations; route domain-only fields/status through Studio sidecar/runtime state.
4. **D2d.4d — arrange, layers and generators:** route generic ordering/arrange operations and domain generator output through the same command boundary with host-generated stable IDs.
5. **D2d.4e — save/load and toolbar:** persist the complete paired Studio JSON snapshot, restore it losslessly, and route undo/redo to the session. Retain a compatibility path for schema-only repositories until migration is proven.

#### D2d.4a — Session-backed host state (implemented in PR #35; validation pending)

- `DigitStudioHostController` owns the paired `DigitStudioEditorSession` privately.
- Consumers receive immutable document/snapshot projections and explicit host operations; no writable history handle is exposed.
- The typed `LayoutSchema` is a read-only compatibility projection. It is never a second writable source of truth.
- JSON replacement constructs and validates the next session before atomically swapping it into the host, clears selection and resets history.
- Selection, mode and snap preferences do not create document revisions.
- Focused tests cover paired document/history, transient state, undo/redo, replacement failure/success, stale commits and selection pruning.

D2d.4b–D2d.4e remain pending; the production `StudioScreen` still uses the legacy route.

The current production path is still `StudioController` + `LayoutCanvas`: the controller mutates `LayoutSchema` and owns a separate legacy undo/redo stack. The paired session and host-controlled canvas are implemented, but they are not yet composed. Do not simply replace the canvas widget: doing so would leave palette, inspector, generators, save/load and toolbar undo/redo mutating the legacy controller while the shared canvas mutates Core.

Deliver D2d.4 as small, testable slices. Each slice must keep the session snapshot and Studio sidecar atomic and must not permit both history stacks to record the same edit:

1. **D2d.4a — session-backed Studio document state:** make one host controller expose the paired session as the source of truth; define explicit schema/sidecar projection and a controlled replacement path. Preserve raw unknown JSON fields.
2. **D2d.4b — geometry and selection:** mount the shared canvas in an opt-in Studio route; connect selection and completed move/resize/rotate callbacks to the session; verify exactly one history entry per gesture.
3. **D2d.4c — palette and inspector:** route insertion and geometry edits through Core document operations; route domain-only fields/status through Studio sidecar/runtime state.
4. **D2d.4d — arrange, layers and generators:** route generic ordering/arrange operations and domain generator output through the same command boundary with host-generated stable IDs.
5. **D2d.4e — save/load and toolbar:** persist the complete paired Studio JSON snapshot, restore it losslessly, and route undo/redo to the session. Retain a compatibility path for schema-only repositories until migration is proven.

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

### D2d.5 — Responsive host composition

- Compact phones: canvas is the primary surface; palette and inspector open as bottom sheets or focused full-screen panels; operation details use a sheet/list rather than a permanent side rail.
- Tablets: canvas remains primary with collapsible side panels and touch-friendly controls.
- Desktop/web: persistent palette and inspector panes around the shared canvas; keyboard shortcuts remain available.
- Use the same shared canvas and command model at every breakpoint. Responsive layout must not change world geometry or serialized units.
- Avoid creating nested gesture detectors around the shared canvas. Extension gestures must use the editor's gesture-capture API.

### D2d.6 — Rollout and removal criteria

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

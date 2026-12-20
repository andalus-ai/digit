# Studio ↔ Shared Editor Integration Contract

## Status

Studio retains its production `LayoutCanvas` + `StudioController` route while an opt-in shared-editor path is validated. The paired document adapter, session, host controller and shared canvas composition exist. Do not switch the production screen until command parity, responsive composition, persistence compatibility and quality gates pass.

## Ownership

| Concern | Owner | Contract |
|---|---|---|
| Canonical nodes, geometry, transforms and revisions | `digit_core` | Domain-neutral spatial document. |
| Pointer routing, gestures, pan/zoom, resize and rotation | `digit_editor` | One shared canvas/gesture engine. |
| Paired Studio JSON and unknown fields | Studio adapter/session | Core snapshot and Studio sidecar move atomically. |
| Document commits, stale revision checks and history | `DigitStudioHostController` | Exactly one active document history. |
| Selection, mode and snap preference | Studio host/UI | Transient state; no document revision. |
| Presets, palette, generators and inspectors | Studio/domain extension | Domain-aware, outside Core/editor. |
| Operational status and telemetry | Studio runtime projection | Never enter design-time geometry history. |
| Persistence, authorization and tenant scope | Host/backend | Persist complete paired Studio JSON. |

## Implemented building blocks

- The lossless adapter maps Studio's metre coordinates to Core logical units with an explicit 1:1 policy. Domain identity, canvas/grid settings, hierarchy, status and unknown JSON fields remain in the Studio sidecar.
- `DigitStudioEditorSession` owns one `DigitDocumentHistory`, validates document identity and expected revision, and keeps the paired sidecar aligned through commit/undo/redo.
- `DigitStudioHostController` privately owns the session. It exposes controlled commit/undo/redo/replacement operations and transient selection/mode/snap state. Its typed `LayoutSchema` is a read-only compatibility projection, never a second writable document.
- `DigitStudioSharedEditor` is the lower-level session adapter for hosts that explicitly manage their own notifications and selection.
- `DigitStudioHostEditor` listens to `DigitStudioHostController` and routes canvas commits, selection and undo/redo through that one host boundary. It captures the rendered revision so stale gesture commits are rejected. It also binds the host snap preference independently from grid visibility.

## Migration sequence

### D2d.0 — Lossless document bridge (merged)

- Open typed schemas or original JSON.
- Preserve unknown root/element fields and Studio-only metadata.
- Reject document identity changes.

### D2d.1 — Domain renderer adapter (merged)

- Adapt `DomainPreset` definitions into the shared renderer registry.
- Render design-time shape, color and labels only.
- Keep runtime status/freshness overlays host-owned.

### D2d.2 — Paired editor session (merged)

- Pair Core document and Studio sidecar.
- Keep one Core history and reject stale revisions.
- Do not own selection, viewport, persistence or runtime state.

### D2d.3 — Host-controlled canvas history (merged)

- Standalone editor keeps self-managed history by default.
- Host-controlled mode creates no private history and emits one immutable update per completed edit.
- Pointer previews never become commits.

### D2d.4 — Map Studio commands to the shared editor (in progress)

#### D2d.4a — Session-backed host state (PR #35 merged; validation repair required)

- Host controller owns the paired session and one history.
- Replacement validates a new session before swapping it atomically.
- Selection, mode and snap preferences remain transient.
- Typed schema is a read-only compatibility projection.
- The final PR #35 Studio workflow failed at analysis; repair the analyzer failure and rerun dependency resolution, analysis and tests before marking this slice validated.

#### D2d.4b — Geometry and selection (PR #56 merged; validation repair required)

- `DigitStudioHostEditor` binds the shared canvas to the host controller.
- Selection updates host UI state and does not create document history.
- Host snap preference controls gesture snapping without forcing the visual grid off.
- Completed canvas edits commit once through the host with the revision captured by the current build.
- Undo/redo are delegated to the host; no second canvas history is created.
- Widget tests cover selection, duplicate/commit, undo and redo, plus grid visibility independent from snapping. PR #56 Studio CI failed at analysis because the adapter passed invalid/duplicated arguments and omitted the Core import; a focused repair and green rerun are required. Add explicit move/resize/rotate gesture parity before rollout.
- Production `StudioScreen` remains unchanged.

#### D2d.4c — Palette and inspector (next)

- Palette insertion resolves domain defaults in Studio, creates stable Core node IDs and commits through host commands.
- Generic geometry edits use Core operations; domain-only metadata/status stays in the Studio host/sidecar.
- Preserve lock, snapping, units and selection behavior.

#### D2d.4d — Arrange, layers and generators

- Preserve order, hierarchy, cascade deletion and descendant-aware duplication.
- Generator batches use host-generated collision-safe IDs and one transaction/history entry.
- Keep domain generators outside shared Core/editor packages.

#### D2d.4e — Persistence and toolbar

- Save and restore the complete paired JSON payload, not only the Core projection.
- Route toolbar and keyboard undo/redo to the host.
- Retain schema-only repository compatibility until versioned migration is proven.

### D2d.5 — Responsive composition

- Compact phones: canvas-first, palette/inspector bottom sheets or focused panels.
- Tablets: canvas-first with collapsible panes.
- Desktop/web: persistent palette and inspector around the same shared canvas.
- Breakpoints must not change world geometry, units or command semantics.

### D2d.6 — Rollout and legacy retirement

Switch the default screen only after:
1. Add/select/multi-select/move/resize/rotate/delete/duplicate parity.
2. Palette, inspector, layers, generators and save/load parity.
3. Unknown-field, hierarchy, status, visibility/lock and stable-ID round trips.
4. Mobile/tablet/desktop widget and accessibility tests.
5. Green Studio and Core format/analyze/test gates.
6. Representative Restaurant, Warehouse, Factory and Parking fixture comparisons.

Retain the legacy canvas as a compatibility fallback until a separate removal change is justified by evidence.

## Non-goals

- No operational status or telemetry in Core document history.
- No domain catalog, generator, inspector or persistence code in `digit_editor`.
- No second selection, gesture, snapping or undo engine.
- No deletion of `LayoutSchema`, `LayoutElement` or legacy JSON support before consumers migrate.
- No implicit conversion of Studio metres to another physical unit.

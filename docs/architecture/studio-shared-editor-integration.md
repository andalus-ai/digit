# Studio ↔ Shared Editor Integration Contract

## Status

Studio retains its production `LayoutCanvas` + `StudioController` route while an opt-in shared-editor path is validated. The paired document adapter, session, host controller, shared canvas composition and paired persistence coordinator exist. `DigitStudioPairedScreen` now provides an initial opt-in route; it does not replace the production default and is not yet feature-parity complete.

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
- Keep one paired Core-plus-sidecar history and reject stale revisions.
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
- PR #35's final Studio workflow failed at analysis; the subsequent PR #62 repair did not make the complete CI matrix green. Keep the slice unvalidated until Studio and Core format/analyze/test gates pass.

#### D2d.4b — Geometry and selection (PR #56 implementation; validation repair in progress)

- `DigitStudioHostEditor` binds the shared canvas to the host controller.
- Selection updates host UI state and does not create document history.
- Host snap preference controls gesture snapping without forcing the visual grid off.
- Completed canvas edits commit once through the host with the revision captured by the current build.
- Undo/redo are delegated to the host; no second canvas history is created.
- Widget tests cover selection, duplicate/commit, undo and redo. Pointer tests must derive coordinates from the actual canvas gesture surface, not the enclosing editor widget (which also contains a toolbar and layers panel).
- The Studio adapter imports the canonical Core document types directly and passes only parameters supported by the shared `LayoutEditorCanvas` API. CI and interaction parity remain required.
- Production `StudioScreen` remains unchanged.

#### D2d.4c — Palette and inspector host commands (in progress)

- `DigitStudioHostController.addElement` resolves a Studio `ElementTypeDef` default into a stable Core node and commits once through the paired session.
- `DigitStudioHostController.setNodeParent` validates a Studio hierarchy change and commits it as one paired sidecar history entry. Core geometry edits and hierarchy edits share one undo/redo stack and monotonic revision.
- Host commands now cover geometry, absolute rotation, label, design-time lock and multi-node removal using Core document operations.
- Palette placement honors the host snap preference and schema grid size; insertion selects the new stable node ID.
- Mutations are rejected in Operation Viewer mode. Operational status remains outside Core history.
- Tests cover insertion, grid snapping, selection, single-step history, inspector geometry/rotation/label/lock edits, undo and read-only mode.
- Parent-link sidecar changes now have an explicit host/session command with stable-ID validation, cycle rejection and paired undo/redo. Live operational status remains outside this history.
- `DigitStudioPairedInspectorPanel` now edits Core-backed label, geometry, rotation and lock through host commands; duplicate and cascade delete also use the paired host. It deliberately does not edit operational status or opaque sidecar properties.
- `DigitStudioPairedLayerPanel` renders the paired sidecar hierarchy in stable document order, routes selection to the host, and commits reorder through one Core operation. Reordering and destructive edits are disabled outside Design mode.
- Remaining: preserve the legacy inspector's full behavior where it is meaningful (especially sidecar-backed properties and status projection), connect generators and keyboard shortcuts, and add widget-level parity before production route rollout.

#### D2d.4d — Arrange, layers and generators

- Preserve order, hierarchy, cascade deletion and descendant-aware duplication.
- Generator batches use host-generated collision-safe IDs and one transaction/history entry.
- Keep domain generators outside shared Core/editor packages.

#### D2d.4d — Arrange, layers and generators (PR #72 and PR #75 merged)

- The layer panel receives a stable-order, flat hierarchy projection from the paired Studio sidecar. Missing legacy parents remain preserved but appear as roots in the projection.
- Parent changes support atomic multi-node updates and cycle validation in one paired history entry.
- Core's existing flat visual-group primitives are exposed through host group/ungroup commands; no second grouping model is introduced.
- Duplication uses Core's existing duplicateNodes operation, preserves document order, remaps parent links for duplicated subtrees, and deliberately does not copy business-entity bindings or operational status.
- Cascade deletion follows Studio parent links and removes descendants in one Core transaction; unrelated nodes and their sidecar data remain untouched.
- Reordering delegates to Core's exact-permutation operation, keeping layer order deterministic.
- addElements accepts domain-generated placements and commits the complete batch once. Domain-specific generator algorithms remain in Studio/domain packs, not Core.
- Tests cover layer depth/order, group/ungroup history, subtree duplication and parent remapping, runtime-status isolation, cascade deletion, reorder and one-step generator undo.
- PR #72 and PR #75 are merged; their complete post-merge CI evidence must still be checked before declaring the slice validated.
- The opt-in paired route now has palette, inspector and layer widget wiring. Save/Open and toolbar undo/redo are already integrated by the paired-screen slice. Generator UI, keyboard shortcuts, operation/view-mode parity and responsive composition remain outstanding. No production route switch is included.

#### D2d.4e — Paired persistence boundary (merged in PR #88)

- DigitStudioHostController.captureSave() captures a detached complete Studio JSON payload plus document ID, revision and host-generation token. exportJson() remains a synchronous convenience.
- isDirty compares the active document identity/revision with the last acknowledged save point. Edits, hierarchy changes, undo and redo remain revision-aware.
- markSaved(capture) acknowledges only that exact captured host generation, document ID and revision. It rejects both edits during an in-flight save and same-ID/same-revision document replacement races.
- replaceJson loads a complete paired payload atomically and establishes a clean baseline only after decoding succeeds.
- Persistence adapters remain host-owned: this API does not select a database, storage provider, tenant scope, authorization policy or trusted timestamp.
- The repository contract now has an optional PairedLayoutRepository capability. Built-in in-memory and REST implementations read/write complete JSON without routing through LayoutSchema; the existing typed LayoutRepository API remains compatible for the legacy route.
- DigitStudioPersistenceCoordinator serializes save/load operations, captures the host snapshot when each queued save starts, and acknowledges only the exact saved generation/revision. This prevents overlapping saves from completing out of order and overwriting newer data.
- Coordinator and REST repository tests cover sidecar/unknown-field round trips and operation ordering.
- `DigitStudioPairedScreen` now binds the host controller and persistence coordinator to an initial toolbar Save/Open flow, dirty indicator, undo/redo and a preset-driven palette. It lists saved layout summaries through the existing provider but loads the full raw paired JSON through the coordinator.
- Opening a different document prompts before discarding dirty edits. Save acknowledgement remains generation/revision-aware.
- The route is opt-in and intentionally narrower than legacy Studio: a Core-backed design inspector and hierarchy layer panel are now integrated, while generators, keyboard shortcuts, Operation Viewer, view-mode controls, optional 3D and responsive composition remain outstanding. `StudioScreen` remains the production default.

### D2d.4f — Opt-in paired Studio screen (initial slice)

- `DigitStudioPairedScreen` owns one `DigitStudioHostController` and one `DigitStudioPersistenceCoordinator` for its lifetime.
- The shared `DigitStudioHostEditor` and preset-driven palette commit through the paired host; undo/redo and dirty state are sourced from that same host.
- Save writes the complete paired JSON. Open uses the typed list only for summaries, then loads the full raw JSON by stable document ID through `PairedLayoutRepository`.
- Dirty document replacement requires explicit confirmation. The existing `StudioScreen` remains the default route.
- This is not parity completion: inspector/layer panels are implemented in D2d.4g, while generators, keyboard shortcuts, Operation Viewer, view-mode controls, 3D and responsive/mobile composition remain follow-up slices. Widget tests and CI must validate the integrated route.

### D2d.4g — Paired inspector and layer panels

- `DigitStudioPairedInspectorPanel` binds selection to Core-backed label, geometry, rotation and lock commands; duplicate and cascade delete commit through the same paired host history.
- Multi-selection actions operate on the host selection. Locked nodes cannot be duplicated or geometry-edited; design mutations are disabled in Operation Viewer mode.
- `DigitStudioPairedLayerPanel` renders hierarchy depth and parent labels from the paired sidecar, selects through host transient state, and reorders through one Core permutation transaction.
- Operational status and opaque Studio sidecar properties are intentionally not edited through Core. Their dedicated projection/editing contract remains future work and must preserve paired sidecar history.
- Widget tests cover palette-to-inspector selection, label editing and layer-panel visibility. CI format/analyze/test evidence is required before validation.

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


### D2d.4h — Paired domain generator integration

- The paired screen resolves one generator from `GeneratorRegistry.forDomain(activeDomain)`. Generator definitions, parameter bounds and generation algorithms remain in Studio/domain; Core and the shared editor remain domain-neutral.
- `DigitStudioGeneratorDialog` builds its form from `GeneratorParam` metadata and previews generated count and canvas dimensions without mutating the active document.
- `DigitStudioHostController.applyGeneratedSchema` validates document identity, domain and positive canvas/grid dimensions, then maps generated elements into Core nodes.
- `DigitStudioEditorSession.commitGenerated` commits Core nodes, all generated parent relationships and canvas/grid sidecar metadata as one paired history snapshot. Undo/redo therefore restores the previous generated document and sidecar together.
- Applying a generator replaces the element set according to the existing `LayoutGenerator.generate` contract. Previous runtime status and domain-entity bindings are intentionally not copied; generated element properties, labels, geometry, rotation and hierarchy are retained.
- The paired route exposes generation only in Design mode. The production legacy route is not switched by this milestone.
- Tests are authored for one-step warehouse hierarchy generation/undo/redo and the restaurant parameter-dialog workflow; CI evidence is required before declaring this slice validated.


### D2d.4i — Host-owned keyboard command routing

- The paired route owns shortcut interpretation because Save/Open are screen operations and document commands must preserve Studio sidecar semantics.
- The route uses Control or Meta as the platform command modifier: `Cmd/Ctrl+S` Save, `Cmd/Ctrl+O` Open, `Cmd/Ctrl+Z` Undo, `Cmd/Ctrl+Shift+Z` or `Cmd/Ctrl+Y` Redo, `Cmd/Ctrl+D` Duplicate, `Cmd/Ctrl+G` Group, `Cmd/Ctrl+Shift+G` Ungroup, and Delete/Backspace Cascade Delete.
- The paired route disables the shared canvas's local key commands and delegates to `DigitStudioHostController`; therefore generated IDs, parent remapping, cascade hierarchy removal, selection pruning and paired history stay in one command path.
- Native text-editing shortcuts are not intercepted while an `EditableText` owns focus. Keyboard command routing is a Studio presentation concern, not a Core or generic editor dependency.
- The generic canvas keeps local keyboard shortcuts enabled by default for standalone/self-managed integrations. The paired host explicitly opts out.


### D2d.4j — Responsive paired Studio composition

- Below 720 logical pixels, the paired route renders the shared canvas as the primary workspace and exposes Palette, Inspector and Layers through a compact navigation bar and scrollable modal bottom sheets.
- Tablet widths use narrower persistent palette and inspector panes with explicit collapse controls; wide desktop/web uses the expanded three-pane layout.
- The responsive branch changes widget composition only. Both branches reuse the same DigitStudioHostController, persistence coordinator, shared canvas, paired history and command semantics. No viewport, camera or panel state is serialized into the authored document.
- Widget tests cover a compact phone, tablet width and desktop width. This remains an opt-in route until the full quality matrix and accessibility review pass.


### D2d.4k — Paired Studio accessibility and interaction parity

- Numeric inspector controls expose their visible labels as actual input semantics; increment/decrement actions have explicit labels and minimum 48×48 logical-pixel targets. Stepper controls are placed below the numeric field so paired X/Y and width/depth fields remain usable in narrow inspector panes.
- Inspector section headings, element IDs, selection state, layer entries and reorder affordances expose meaningful semantics. Layer rows keep a minimum 56-pixel height and explicit reorder tooltips.
- Palette actions announce the element being added; compact bottom sheets expose a dismiss barrier label and semantic heading. Toolbar and responsive pane toggles retain descriptive tooltips.
- Widget tests assert semantic labels, selected state, dismiss affordances and touch target dimensions. Screen-reader behavior still requires manual VoiceOver/TalkBack verification on supported devices.


### Canvas semantic projection

The shared canvas projects each visible Core node into a semantic target positioned from the node's transformed corners after applying the active viewport translation and scale. The semantic label includes the meaningful node name (or kind fallback) and stable editor ID. The selected flag reflects the same transient selection used by pointer interaction. Locked nodes remain discoverable with a locked value but expose no selection action; invisible nodes have no semantic target.

This projection is presentation-only. It does not modify the canonical layout document, persist viewport state, create a second selection model, or own document history. Selection activation calls the same selection callback as pointer selection, allowing an embedding host to remain authoritative.


### D2d.4o — Paired keyboard resize and rotation

The paired Studio keyboard handler extends the existing host-owned arrow nudge model:

- Alt+Arrow changes width or height by the active grid step when snapping is enabled, otherwise one world unit. Shift+Alt+Arrow applies ten steps. Dimensions clamp to at least one logical unit.
- Q/E rotates each selected visible, unlocked node by five degrees in the negative/positive direction. Each node rotates around its own authored pivot; this is not a group-orbit transform.
- `DigitStudioHostController` applies the full selected set as one immutable Core transform and one paired session history entry. Undo/redo therefore restores the complete prior selection geometry/rotation and its paired sidecar snapshot.
- The paired route continues to disable canvas-local document shortcuts. The generic canvas is not a second keyboard command owner in this composition.
- Native text editing remains unhandled while an `EditableText` owns focus. Geometry commands remain unavailable outside Design mode through the host's mode guard.

The resize/rotation keyboard mapping is intentionally host-specific because paired Studio owns mode, sidecar and history semantics. Do not move these commands into Core or create a second editor shortcut layer.

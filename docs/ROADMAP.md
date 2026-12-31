# Digit Roadmap

This roadmap carries forward the existing spatial/editor implementation while broadening the product into a domain-neutral digital-twin platform. Digit is not a blank repository: the core, editor, asset, archive, import, collaboration and Studio code already exists. Milestones focus on making those capabilities coherent, tested and composable.

## Foundation and integration

- [x] **D0 — Product and architecture foundation:** establish Digit identity, domain-neutral architecture, package ownership, migration rules and roadmap.
- [x] **D1 — Source and provenance inventory:** record the Alhambra source package set, milestone provenance, legacy trees and known manifest risks. See [D1 source inventory](migration/source-inventory-d1.md).
- [ ] **D2a — Package health and build gates:** make each existing package consumable, align public entrypoints/dependencies, add package-local CI and verify the complete package graph. Studio package repair and analyzer-gate changes are merged in [PR #4](https://github.com/andalus-ai/digit/pull/4), [PR #6](https://github.com/andalus-ai/digit/pull/6), and [PR #8](https://github.com/andalus-ai/digit/pull/8); Studio CI passed on run #7 and after the Studio/Core adapter merge. Core CI was added in [PR #10](https://github.com/andalus-ai/digit/pull/10). Core API constructor/import repairs landed in [PR #12](https://github.com/andalus-ai/digit/pull/12), and adapter/Core follow-up landed in [PR #13](https://github.com/andalus-ai/digit/pull/13). Main-branch Core run [#28](https://github.com/andalus-ai/digit/actions/runs/50341607458) resolves dependencies but fails the strict formatter gate: 28 of 30 Dart files need formatting; analysis and tests are skipped. D2a remains open; fix formatting without weakening the gate, then complete analyze/tests and package-graph verification. See [Core CI baseline findings](migration/core-ci-baseline-d2a.md).
- [x] **D2b — Canonical editor consolidation:** `digit_editor` is the full-featured shared editor; `digit_editor_flutter` is retained as a deprecated compatibility adapter in [PR #7](https://github.com/andalus-ai/digit/pull/7). Do not maintain two independent editor engines.
- [ ] **D2c — Studio-to-Core document adapter:** implementation merged in [PR #13](https://github.com/andalus-ai/digit/pull/13). The adapter maps stable IDs, kinds, labels, metre-based geometry (explicit 1:1 logical-unit mapping), rotation, lock/visibility and opaque properties to Core nodes. Studio-owned canvas/domain metadata, hierarchy, operational status and unknown JSON fields remain in a sidecar paired with the Core snapshot. Studio CI passed; final completion remains gated on a green strict Core CI run and retained round-trip compatibility fixtures.
- [x] **D2d.0 — Studio shared-editor document bridge:** merged in [PR #16](https://github.com/andalus-ai/digit/pull/16). The bridge exposes typed-schema and lossless raw-JSON entry points and applies shared Core document changes while retaining the Studio sidecar. Its Studio CI passed dependency resolution, analysis and tests.
- [x] **D2d.1 — Domain renderer adapter:** merged in [PR #18](https://github.com/andalus-ai/digit/pull/18). Studio adapts each `DomainPreset`/`ElementTypeDef` to the shared immutable `LayoutComponentRegistry`, with design-time shape/color/label rendering and no runtime status. Follow-up test-import and shared-editor package API compatibility fixes are included in [PR #20](https://github.com/andalus-ai/digit/pull/20); Studio CI passed dependency resolution, analyzer and tests on commit `143ec923`.
- [x] **D2d.2 — Studio editor session/controller:** implemented in [PR #20](https://github.com/andalus-ai/digit/pull/20). `DigitStudioEditorSession` pairs the Core document and Studio sidecar in one paired history, rejects stale revisions/identity changes, and restores both through undo/redo. Studio CI passed on the merged implementation.
- [x] **D2d.3 — Controlled shared-editor history:** merged in [PR #22](https://github.com/andalus-ai/digit/pull/22). `DigitEditorHistoryMode.hostControlled` disables canvas-local history/undo controls and emits completed immutable updates; self-managed mode remains the compatibility default. Studio workflow run #53 passed.
- [ ] **D2d.4 — Map Studio commands to the shared editor:** migration contract and command/history audit are documented in [Studio Command Ownership Audit](architecture/studio-command-ownership-audit.md). D2d.4a host state, D2d.4b shared canvas and the D2d.4b adapter repair are merged in [PR #35](https://github.com/andalus-ai/digit/pull/35), [PR #56](https://github.com/andalus-ai/digit/pull/56) and [PR #62](https://github.com/andalus-ai/digit/pull/62); their CI evidence remains non-green. D2d.4c paired hierarchy history and D2d.4d arrange/layers/generator commands are merged in [PR #72](https://github.com/andalus-ai/digit/pull/72) and [PR #75](https://github.com/andalus-ai/digit/pull/75), but post-merge CI validation remains outstanding. D2d.4e now includes a host-owned paired persistence boundary and a serialized coordinator over the optional PairedLayoutRepository capability. Built-in in-memory and REST repositories preserve complete JSON sidecars and unknown fields; coordinator tests cover save/load and operation ordering. Paired persistence and the initial opt-in toolbar Save/Open integration are merged in [PR #88](https://github.com/andalus-ai/digit/pull/88) and [PR #90](https://github.com/andalus-ai/digit/pull/90); production Studio remains on the legacy route until full widget parity and quality gates pass. See [Studio shared-editor integration](architecture/studio-shared-editor-integration.md).
- [ ] **D2d.4f — Opt-in paired Studio screen:** an initial `DigitStudioPairedScreen` now composes the host controller, shared canvas, preset palette, undo/redo and paired Save/Open flow. This route remains opt-in and lacks generators, keyboard shortcuts, Operation Viewer, view-mode/3D and responsive parity; inspector/layer panels are added in D2d.4g. Tests are authored and CI validation is pending.
- [ ] **D2d.4g — Paired inspector and layers:** the opt-in paired route now has a Core-backed design inspector (label, geometry, rotation, lock, duplicate and cascade delete) and a hierarchy-aware reorderable layer list. Both use the same host selection/history; runtime status and opaque sidecar properties remain untouched. Widget coverage and CI validation are pending.
- [ ] **D2d.5 — Responsive shared canvas composition:** compact/mobile sheets and focused panels, tablet collapsible panes, wide persistent palette/inspector; one shared canvas and command model at every breakpoint. Keep legacy canvas fallback until interaction parity tests pass.
- [ ] **D2d.6 — Rollout and legacy retirement:** compare restaurant, warehouse, factory and parking fixtures; remove legacy canvas only after round-trip and behavior parity evidence.
- [ ] **D3 — Schema and API compatibility:** define package naming, schema ownership, compatibility aliases, migrations and deprecation policy.
- [ ] **D4 — Repository-wide quality gates:** establish Dart/Flutter SDK constraints, package dependency validation, CI matrix, format/analyze/test gates and supported platforms.

## Shared spatial platform

- [ ] Coordinate frames, units, floors/levels, sites/buildings and spatial hierarchy.
- [ ] Stable spatial-node, asset, domain-entity and document identities.
- [ ] Canonical document serialization, opaque extension preservation and migrations.
- [ ] Constraints, snapping, grouping, layers, history and gesture transactions.
- [ ] Versioned asset library, media manifests, processing and portable import/export.
- [ ] Mobile-first 2D editor, inspectors, accessibility and responsive tooling.
- [ ] Optional 3D visualization, scene adapters, picking and synchronized 2D/3D views.
- [ ] Collaboration presence, edit leases, fencing, conflict UX and durable publication.
- [ ] Runtime projections, telemetry references, freshness indicators and event integration.

## Domain packs

- [ ] **Restaurant:** venue, building/floor, area, table, seat, kitchen/service zones; reservation and service workflows remain owned by their systems.
- [ ] **Factory:** site/building, production line, machine, workstation, safety zone, utility route; production and maintenance workflows remain external domain capabilities.
- [ ] **Parking:** facility/level, parking bay, accessible bay, entry/exit, charging point, guidance zone; payments and parking sessions remain external domain capabilities.
- [ ] **Warehouse and logistics:** storage zone, rack, bin, dock, conveyor, route; inventory and fulfillment remain external systems.
- [ ] **Retail/campus/other:** add only when concrete reuse requirements justify a domain pack.

## Digital-twin runtime and monitoring

- [ ] Provider-neutral runtime snapshot and event contracts.
- [ ] Timestamp, source, sequence/version, quality and freshness semantics.
- [ ] Entity-to-spatial projection and state overlays.
- [ ] Historical playback and time-series integration contracts.
- [ ] Alert/threshold visualization and operational dashboards.
- [ ] Offline, degraded, stale and reconnect states.

## Governance

- Every milestone has one focused PR with docs, tests and explicit validation evidence.
- Domain extensions must demonstrate reuse of shared spatial primitives.
- No domain-specific workflow enters spatial core.
- No source deletion before consumer, persistence and fixture migration is proven.
- Optional capabilities remain optional; 2D core must not depend on 3D or realtime providers.
- Tests authored, tests executed and CI results are recorded separately.


## Multi-perspective visualization (MP)

See [Multi-Perspective Visualization architecture](architecture/multi-perspective-visualization.md).

- [ ] **MP0 — Coordinate, camera and compatibility contracts:** partially implemented. `DigitCoordinateFrame` now formalizes the default X-east/Y-north/Z-up convention and explicit unit enum; remaining work is world/local transform composition, explicit per-document frame migration and compatibility fixtures.
- [ ] **MP1 — 2D/isometric view shell:** partially implemented. Core exposes `DigitViewMode` and deterministic isometric projection; Studio has a 2D/isometric switcher and a read-only isometric preview over existing elements. Remaining work is camera fit/reset state, isometric hit testing/selection and cross-view widget coverage. The 3D option remains disabled until MP2.
- [ ] **MP2 — Optional 3D visualization adapter:** renderer, GLB fallback, stable-ID picking, explicit multi-level 3D DTOs and optional Studio host composition are implemented in slices. Remaining: full integration/widget coverage, parent-child transform hierarchy, deterministic GPU resource lifecycle, device profiling and Studio multi-floor source mapping.
- [ ] **MP3 — Volumetric authoring:** shared transient level descriptor/visibility contract is now in Core; next wire it across Studio plan/isometric/optional 3D. Persisted level relationships, explicit depth/height/volume semantics and canonical 3D transform transactions remain gated on schema/versioning and shared-history design.
- [ ] **MP4 — Production readiness:** mobile/desktop profiling, LOD, instancing, streaming, memory budgets and domain asset variants.

MP milestones must preserve one document and one editor transaction/history path. 2D-only consumers must remain buildable without the optional 3D capability.

**PR #26 validation snapshot:** Digit Studio dependency resolution, analyzer and Flutter tests pass. Digit Core dependency resolution passes, but its strict formatter gate fails because 30 of 32 Core source/test files are reported as needing formatting (including the newly added projection source and test); Core analyzer and tests are therefore skipped by the existing workflow. Do not weaken the gate. Complete the existing Core formatting cleanup in its own focused quality-gate work, then rerun Core analysis/tests.


### MP2 implementation snapshot

The optional `digit_visualization_3d` package now includes a read-only
Flutter Scene adapter with renderer-neutral box, version-pinned GLB asset and
multi-level floor descriptors. It supports orbit/pinch/wheel navigation,
on-demand rendering for static scenes, explicit fallback bounds for model
loading/failure, absolute level elevations, visibility filtering and duplicate
stable-ID validation.

Pointer selection raycasts the rendered scene, resolves nested GLB mesh hits
to their owning stable Digit asset/node IDs, and reports through the same host
selection callback as semantic selection. The renderer adapter owns the
Flutter Scene Y-up to Digit Z-up conversion. A renderer-neutral axis-aligned
AABB picker remains available for primitive geometry and unit-tested
intersection behavior.

MP2 is still in progress. Studio host composition and synchronized selection
across 2D/isometric/3D, deterministic GPU lifecycle/disposal tests, and
representative-device frame-time/memory profiling remain open. The 3D adapter
stays optional and read-only; MP3 owns volumetric editing and must use the
shared editor command/history path.


### MP3 foundation — renderer-neutral level view contract

Core now provides a shared level descriptor (stable ID, plan bounds, absolute
world-space elevation) and immutable visibility policy. This is presentation
state only and does not change the canonical Digit document or Studio sidecar.


### MP3 — Studio multi-level presentation integration

Studio now accepts host-owned `DigitLevelDescriptor` records and an explicit
stable-element-ID to level-ID resolver. The controller stores level visibility
as transient UI state, outside layout serialization and undo history. Plan
rendering filters by the same visible-level policy; isometric rendering uses
the level's absolute elevation and plan bounds. The optional 3D adapter exposes
a level-aware builder that maps those same descriptors to scene floors and
passes the same visibility set to the renderer.

The existing four-argument `Studio3DViewBuilder` remains source-compatible.
Hosts opting into multi-level 3D should use
`StudioScreen.multiLevelScene3DBuilder` with
`buildDigitStudioMultiLevel3DView`. Floor membership remains host-owned;
Studio does not reinterpret containment or change its persisted schema.


### D2d.4h — Paired domain generator integration

- The paired route resolves the active domain generator through the existing `GeneratorRegistry`; no duplicate generator catalog or algorithm is introduced.
- A shared parameter dialog renders each generator's declared numeric inputs and previews element count and generated canvas dimensions.
- Applying a result replaces the authored element set through one paired session commit. Core nodes, generated parent links and canvas/grid sidecar metadata move together through undo/redo.
- The generated document must retain active document identity and domain. Runtime status and business-entity bindings from the previous layout are not copied.
- Coverage is authored for warehouse parent-child generation and the restaurant screen workflow. Formatter/analyzer/widget-test CI remains required before validation.


### D2d.4i — Host-owned paired keyboard commands

- The paired Studio route owns platform-aware keyboard command routing (Control on Windows/Linux, Meta on macOS) for Save, Open, Undo/Redo, Duplicate, Group/Ungroup and Delete/Backspace.
- Host-controlled `LayoutEditorCanvas` disables its own document shortcuts so commands cannot bypass paired sidecar/history semantics. Standalone/self-managed editor behavior remains enabled by default.
- Text inputs retain native editing shortcuts; the screen does not consume commands while an `EditableText` owns focus.
- Duplicate and cascade delete use paired host APIs; grouping and ungrouping use host commands and the same history as inspector/layer edits.
- Widget coverage is authored for duplicate/undo/redo routing. Full formatter/analyzer/test CI is required before validation.


### D2d.4j — Responsive paired Studio composition

- Compact viewports below 720 logical pixels keep the shared canvas as the primary full-screen workspace; Palette, Inspector and Layers open in scrollable modal bottom sheets from a compact navigation bar.
- Tablet widths use narrower persistent panes with explicit palette/inspector collapse controls. Wide desktop/web layouts retain the expanded three-pane composition.
- Breakpoint changes affect only presentation. The route continues to own one paired host, one persistence coordinator, one document history and the same host command APIs.
- Responsive widget coverage is authored for compact phone, tablet and desktop widths. Formatter, analyzer and full Studio/Core CI remain required before rollout.


### D2d.4k — Paired Studio accessibility and interaction parity

- Numeric fields use associated input labels and 48×48 minimum stepper targets; stepper layout remains usable in narrow side panels.
- Inspector headings, stable element IDs, lock state, layer selection/reorder, palette add actions and compact-sheet dismissal expose explicit accessibility semantics.
- Automated semantics and target-size widget tests are authored. Manual VoiceOver/TalkBack and keyboard-only device/browser verification remain release checks.
- Compact Palette, Inspector and Layers sheets temporarily own focus; after any dismissal path, restore focus to the existing paired Studio host command scope.
- Keep one keyboard command handler and the existing `DigitStudioHostController` history path. Do not add a second editor/session or enable canvas-local document shortcuts.
- Widget coverage opens and dismisses a compact panel, then verifies host-owned keyboard undo is still received. Native text-editing shortcuts remain unhandled while an editable control owns focus.
- This is an incremental interaction-parity gate, not a claim that full canvas keyboard selection/move/resize/rotation parity is complete.


### MP3c — Spatial hierarchy transform operations

- [x] Add atomic batch reparenting with explicit preserve-local and preserve-world modes in Core.
- [x] Add matrix inversion and checked affine-to-TRS decomposition; reject shear, reflection and singular transforms.
- [x] Validate the final graph independent of batch input order and preserve immutable source snapshots.
- [x] Add explicit reject-or-cascade deletion and subtree duplication with injected stable-ID generation and internal parent remapping.
- [ ] Lift Studio sidecar hierarchy into a versioned spatial snapshot and pair it with Core v2 history.
- [ ] Add v1 golden fixtures and end-to-end Studio sidecar compatibility tests before enabling v2 persistence.


### D2d.4m — Canvas node semantic navigation

- The shared 2D canvas exposes visible nodes as individual semantic targets, labeled with their meaningful node name/kind and stable editor ID.
- Semantic hit regions are derived from each node's transformed corners and the active viewport; small nodes receive a minimum accessible target size.
- Semantic selection uses the existing canvas selection callback and therefore remains compatible with host-controlled selection/history. Locked nodes are announced as locked and cannot be selected; invisible nodes are omitted.
- Tests cover semantic discovery, selected state and locked-node behavior. Screen-reader traversal and activation still require manual VoiceOver/TalkBack verification.
- This does not yet provide keyboard move/resize/rotation commands or establish full paired-editor interaction parity.


### MP3e — Studio spatial v2 migration and paired session

An opt-in migration API now lifts validated legacy Studio hierarchy into the
Core spatial document and separates non-spatial Studio extension metadata into
a versioned sidecar. Operational status is extracted separately and excluded
from design-time history. A dedicated spatial Studio session commits the
document and sidecar atomically with monotonic revisions and paired undo/redo.
The legacy planar adapter/session and persistence route remain unchanged.
An opt-in `DigitStudioSpatialPersistenceCoordinator` now stores the Core v2
codec and Studio sidecar as one versioned bundle through a separate
`SpatialLayoutRepository` contract. The in-memory implementation keeps v2
records in a separate key space from legacy v1 layouts; save acknowledgements
are revision/generation-safe, and malformed loads cannot replace the active
session. Runtime status remains excluded. Remaining gates: green Studio/Core
CI, golden migration fixtures from real legacy layouts, a production backend
implementation of `SpatialLayoutRepository`, and widget/command parity before
any production route rollout.
### D2d.4m — Keyboard canvas navigation and nudge

- Visible canvas nodes expose focusable semantic targets with stable IDs, accessible labels, selection state and lock state. Keyboard focus selects an unlocked node without changing document revision.
- Paired Studio handles arrow-key movement through `DigitStudioHostController`; one key event creates one atomic transform transaction for all selected unlocked nodes.
- Default nudge is one active grid step when snapping is enabled, otherwise one world unit. Shift+Arrow uses ten steps. Locked selected nodes are skipped.
- Core/editor package retains renderer-neutral semantics and does not own paired document history. Studio host remains the only mutation/history boundary.
- Coverage checks focus traversal, locked-node exclusion, exact movement deltas and paired undo. Full formatter/analyzer/widget CI remains required before validation.


### D2d.4o — Paired keyboard resize and rotation

- Paired Studio now routes Alt+Arrow resize and Q/E rotation through its existing host keyboard handler; text-editing focus and command-modifier shortcuts retain their existing behavior.
- Resize applies the active grid step (or one world unit when snapping is off) to each selected visible/unlocked node, with Shift multiplying the step by ten and a one-unit minimum dimension.
- Q/E applies a five-degree relative rotation to each selected visible/unlocked node around its own authored pivot. Multi-selection is one atomic Core transform and one paired history entry.
- `DigitStudioHostController` remains the only mutation/history boundary. No generic canvas shortcuts, second history stack or sidecar schema changes are introduced.
- Widget tests cover exact resize/rotation changes and paired undo. Formatter, analyzer, paired Studio tests and manual keyboard-only/accessibility verification remain required before validation or rollout.

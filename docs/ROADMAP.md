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
- [x] **D2d.2 — Studio editor session/controller:** implemented in [PR #20](https://github.com/andalus-ai/digit/pull/20). `DigitStudioEditorSession` pairs the Core document and Studio sidecar, owns one Core history, rejects stale revisions/identity changes, and carries sidecar data through undo/redo. Studio CI passed on the merged implementation.
- [x] **D2d.3 — Controlled shared-editor history:** merged in [PR #22](https://github.com/andalus-ai/digit/pull/22). `DigitEditorHistoryMode.hostControlled` disables canvas-local history/undo controls and emits completed immutable updates; self-managed mode remains the compatibility default. Studio workflow run #53 passed.
- [ ] **D2d.4 — Map Studio commands to the shared editor:** migration contract and command/history ownership audit added in [Studio Command Ownership Audit](architecture/studio-command-ownership-audit.md). Production remains on `LayoutCanvas` + `StudioController`; no canvas-only replacement. D2d.4a must establish one session-backed host state and one history before opt-in geometry integration. Follow with D2d.4b shared geometry/selection; D2d.4c palette/inspector; D2d.4d arrange/layers/generators; D2d.4e paired save/load and toolbar undo/redo. See [Studio shared-editor integration](architecture/studio-shared-editor-integration.md).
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
- [ ] **MP3 — Volumetric authoring:** explicit depth/height/volume semantics and canonical 3D transform transactions integrated with shared history.
- [ ] **MP4 — Production readiness:** mobile/desktop profiling, LOD, instancing, streaming, memory budgets and domain asset variants.

MP milestones must preserve one document and one editor transaction/history path. 2D-only consumers must remain buildable without the optional 3D capability.

**PR #26 validation snapshot:** Digit Studio dependency resolution, analyzer and Flutter tests pass. Digit Core dependency resolution passes, but its strict formatter gate fails because 30 of 32 Core source/test files are reported as needing formatting (including the newly added projection source and test); Core analyzer and tests are therefore skipped by the existing workflow. Do not weaken the gate. Complete the existing Core formatting cleanup in its own focused quality-gate work, then rerun Core analysis/tests.


### MP2 implementation snapshot

The optional package `digit_visualization_3d` now provides a Flutter Scene-backed read-only scene view and renderer-neutral box DTO. It maps Digit Z-up coordinates to the renderer's Y-up frame at the adapter boundary, supports orbit/pinch/wheel camera navigation, retains geometry/material instances for unchanged node dimensions and exposes semantic node selection. It is not a dependency of Core, Editor or the 2D Studio package. The package requires Flutter 3.47.6+ and native hosts must explicitly enable Flutter GPU.

MP2 remains in progress: canonical pointer raycast picking, imported asset loading/fallback, floor and hierarchy mapping, deterministic resource disposal tests, Studio host composition and device-level performance profiling are not yet delivered. The adapter is visualization-only; MP3 still owns volumetric authoring and shared edit/history integration.


### MP2 follow-up — GLB asset mapping and fallback

The optional adapter now accepts validated `DigitSceneAsset` descriptors in addition to procedural boxes. The host resolves stable Digit asset IDs and immutable versions to application-bundle GLB paths; the renderer package does not fetch arbitrary URLs or own authorization. Flutter Scene's declarative `SceneModel` loads the model and provides a cuboid placeholder both while loading and when loading fails. Explicit fallback bounds keep the scene legible without treating the placeholder as canonical geometry. The adapter maps model scale from Digit X/Y/Z to renderer X/Z/Y and rejects duplicate IDs across model and primitive nodes. Static scenes opt into on-demand rendering with a short settle window; camera gestures rebuild the view.

This advances model import/fallback but does not complete MP2. Pointer raycast selection, floor/hierarchy mapping, Studio composition, GPU lifecycle stress tests and device profiling remain open. Host apps must configure Flutter Scene's asset build hook and bundle manifest for shipped GLB models.

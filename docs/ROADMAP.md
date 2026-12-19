# Digit Roadmap

This roadmap carries forward the existing spatial/editor implementation while broadening the product into a domain-neutral digital-twin platform. Digit is not a blank repository: the core, editor, asset, archive, import, collaboration and Studio code already exists. Milestones focus on making those capabilities coherent, tested and composable.

## Foundation and integration

- [x] **D0 — Product and architecture foundation:** establish Digit identity, domain-neutral architecture, package ownership, migration rules and roadmap.
- [x] **D1 — Source and provenance inventory:** record the Alhambra source package set, milestone provenance, legacy trees and known manifest risks. See [D1 source inventory](migration/source-inventory-d1.md).
- [ ] **D2a — Package health and build gates:** make each existing package consumable, align public entrypoints/dependencies, add package-local CI and verify the complete package graph. Studio package repair and analyzer-gate changes are merged in [PR #4](https://github.com/andalus-ai/digit/pull/4), [PR #6](https://github.com/andalus-ai/digit/pull/6), and [PR #8](https://github.com/andalus-ai/digit/pull/8); Studio CI passed on run #7 and after the Studio/Core adapter merge. Core CI was added in [PR #10](https://github.com/andalus-ai/digit/pull/10). Core API constructor/import repairs landed in [PR #12](https://github.com/andalus-ai/digit/pull/12), and adapter/Core follow-up landed in [PR #13](https://github.com/andalus-ai/digit/pull/13). Main-branch Core run [#28](https://github.com/andalus-ai/digit/actions/runs/50341607458) resolves dependencies but fails the strict formatter gate: 28 of 30 Dart files need formatting; analysis and tests are skipped. D2a remains open; fix formatting without weakening the gate, then complete analyze/tests and package-graph verification. See [Core CI baseline findings](migration/core-ci-baseline-d2a.md).
- [x] **D2b — Canonical editor consolidation:** `digit_editor` is the full-featured shared editor; `digit_editor_flutter` is retained as a deprecated compatibility adapter in [PR #7](https://github.com/andalus-ai/digit/pull/7). Do not maintain two independent editor engines.
- [ ] **D2c — Studio-to-Core document adapter:** implementation merged in [PR #13](https://github.com/andalus-ai/digit/pull/13). The adapter maps stable IDs, kinds, labels, metre-based geometry (explicit 1:1 logical-unit mapping), rotation, lock/visibility and opaque properties to Core nodes. Studio-owned canvas/domain metadata, hierarchy, operational status and unknown JSON fields remain in a sidecar paired with the Core snapshot. Studio CI passed; final completion remains gated on a green strict Core CI run and retained round-trip compatibility fixtures.
- [x] **D2d.0 — Studio shared-editor document bridge:** merged in [PR #16](https://github.com/andalus-ai/digit/pull/16). The bridge exposes typed-schema and lossless raw-JSON entry points and applies shared Core document changes while retaining the Studio sidecar. Its Studio CI passed dependency resolution, analysis and tests.
- [x] **D2d.1 — Domain renderer adapter:** merged in [PR #18](https://github.com/andalus-ai/digit/pull/18). Studio adapts each `DomainPreset`/`ElementTypeDef` to the shared immutable `LayoutComponentRegistry`, with design-time shape/color/label rendering and no runtime status. Follow-up removal of the unused test import is included in [PR #20](https://github.com/andalus-ai/digit/pull/20); the workflow now reaches tests but exposed shared-editor package compile failures, so D2d.1 verification remains pending.
- [ ] **D2d.2 — Studio editor session/controller:** implementation in progress in [PR #20](https://github.com/andalus-ai/digit/pull/20). `DigitStudioEditorSession` pairs the Core document and Studio sidecar, owns one Core document history, rejects stale revisions/identity changes, and carries sidecar data through undo/redo. This is a host session primitive; production canvas wiring remains gated on a controlled-history editor API. The first Studio CI run reached tests but failed to compile the shared editor packages; the PR now repairs stale package imports, versioned-asset API usage, rotation constructor names and the missing snap compatibility export. Re-run CI before treating D2d.2 as verified. The first Studio CI run reached tests but failed to compile the shared editor packages; the PR now repairs stale package imports, versioned-asset API usage, rotation constructor names and the missing snap compatibility export. Re-run CI before treating D2d.2 as verified.
- [ ] **D2d.3 — Shared canvas composition:** replace the legacy canvas only behind tested responsive host composition. Add round-trip interaction tests for add/select/move/resize/rotate/delete/duplicate/undo/redo/save/load and keep the legacy canvas fallback until parity evidence is complete.
- [ ] **D2d.4 — Studio shared-canvas composition:** implemented as an opt-in Studio presentation adapter in [PR #24](https://github.com/andalus-ai/digit/pull/24). It composes the paired session, domain renderer registry and shared canvas using host-managed history; selection stays host-controlled and runtime status stays outside the design-time renderer. CI and interaction parity are pending; production `StudioScreen` remains on the legacy canvas.\n- [ ] **D3 — Schema and API compatibility:** define package naming, schema ownership, compatibility aliases, migrations and deprecation policy.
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

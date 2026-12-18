# Digit Roadmap

This roadmap carries forward the layout-builder milestones while broadening the product into a domain-neutral digital-twin platform. Milestone numbers from the former Alhambra work are retained as provenance; Digit milestones may be regrouped after the source audit.

## Foundation and migration

- [ ] **D0 — Product and architecture foundation:** establish Digit identity, domain-neutral architecture, package ownership, migration rules, and roadmap. Draft PR: [#1](https://github.com/andalus-ai/digit/pull/1).
- [x] **D1 — Source and provenance inventory baseline:** inventory the 14 existing packages, 126 Dart files, 48 test files, M0–M40 docs, legacy trees and manifest-level risks. See [D1 source inventory](migration/source-inventory-d1.md). This is an audit baseline, not a migration authorization or compile/test sign-off.
- [ ] **D2 — Reconcile the existing Digit package graph:** audit the code already present in Digit, repair manifest/package mismatches, resolve duplicate editor boundaries, and verify workspace dependencies and tests. Do not re-transfer or duplicate existing packages.
- [ ] **D3 — Schema and API compatibility:** define package naming, schema ownership, compatibility aliases, migrations, and deprecation policy.
- [ ] **D4 — Build and quality gates:** establish Dart/Flutter SDK constraints, CI matrix, format/analyze/test gates, package dependency checks, and supported platforms.

## Shared spatial platform

- [ ] Coordinate frames, units, floors/levels, sites/buildings and spatial hierarchy.
- [ ] Stable spatial-node, asset, and domain-entity identity.
- [ ] Canonical document serialization and migration.
- [ ] Constraints, snapping, grouping, layers, history and transactions.
- [ ] Asset library, version lineage, media manifests and portable import/export.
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

- Every milestone has one focused PR with docs, tests, and explicit validation evidence.
- Domain extensions must demonstrate reuse of shared spatial primitives.
- No domain-specific workflow enters spatial core.
- No source deletion before consumer, persistence and fixture migration is proven.
- Optional capabilities remain optional; 2D core must not depend on 3D or realtime providers.

# D1 — Digit source and migration inventory

**Status:** repository-tree and source-manifest audit; migration is not yet authorized.  
**Source snapshot:** `andalus-ai/alhambra` `main`, tree `f489d89e4eef9e2074a83a73e3e888587979a6cd`.  
**Target snapshot:** Digit foundation branch `docs/digit-foundation-m0`; this D1 branch is stacked on that foundation.  
**Purpose:** establish a traceable baseline before moving implementation into `andalus-ai/digit`.

## 1. Executive findings

1. Alhambra already contains a substantial, separately packaged layout subsystem under `modules/digit/`. Digit is not a blank-slate implementation to recreate.
2. The inspected source snapshot contains **14 Dart packages, 126 Dart files, 48 test files and 41 milestone/architecture documents** in that subsystem. These are repository-tree counts, not proof that all tests pass.
3. Package IDs and descriptions still use the Alhambra namespace. Preserve current package IDs and schema identifiers during the first source transfer; handle namespace migration separately with a compatibility plan.
4. There are two newer Flutter editor packages (`layout_editor` and `layout_editor_flutter`) whose boundaries overlap and require reconciliation. A separate legacy POS-oriented builder remains under `modules/digit/layout_builder/`, alongside the historical generated-template wrapper under `modules/tools/ky_layout_builder/`.
5. M0–M3 audits describe earlier source snapshots. Their old duplicate-tree measurements and paths are provenance, not proof of current byte identity or current consumers.
6. M40 provides collaboration contracts and a runtime session adapter, not a complete hosted collaboration product. Host transport, authorization, durable storage, UI overlays and conflict UX remain separate responsibilities.

## 2. Current package inventory

All source paths below are in Alhambra, not yet migrated into Digit.

| Source directory | Actual package ID | Dart files | Test files | Main responsibility |
|---|---|---:|---:|---|
| `layout_core` | `alhambra_layout_core` | 29 | 12 | Pure-Dart geometry, documents, codecs, assets, portable package |
| `layout_editor_core` | `alhambra_layout_editor_core` | 13 | 5 | Framework-neutral viewport, selection, gestures, snapping, arrange |
| `layout_editor` | `alhambra_layout_editor` | 22 | 10 | Flutter canvas and editor presentation |
| `layout_editor_flutter` | `alhambra_layout_editor_flutter` | 4 | 1 | Second Flutter canvas/registry package; overlap requires reconciliation |
| `layout_archive` | `alhambra_layout_archive` | 5 | 1 | ZIP archive adapter |
| `layout_import` | `alhambra_layout_import` | 3 | 1 | Host-adaptable import staging lifecycle |
| `layout_asset_library` | `alhambra_layout_asset_library` | 3 | 1 | Provider-neutral asset catalog/reference lifecycle |
| `layout_asset_processing` | `alhambra_layout_asset_processing` | 3 | 1 | Processing jobs and rendition contracts |
| `layout_asset_raster` | `alhambra_layout_asset_raster` | 3 | 1 | Raster image processing adapter |
| `layout_asset_vector` | `alhambra_layout_asset_vector` | 3 | 1 | SVG sanitization/vector processing adapter |
| `layout_asset_shape` | `alhambra_layout_asset_shape` | 5 | 1 | Custom vector-shape validation and canonical processing |
| `layout_asset_shape_preview` | `alhambra_layout_asset_shape_preview` | 4 | 1 | Raster preview for normalized shapes |
| `layout_asset_shape_editor` | `alhambra_layout_asset_shape_editor` | 24 | 10 | Optional Flutter shape/composite editing |
| `layout_collaboration` | `alhambra_layout_collaboration` | 5 | 2 | Transport-neutral presence, leases, changes and session adapter |

**Count caveat:** files are counted by tracked path suffix in the recursive Git tree. Generated files, code quality, coverage, compile success and runtime reachability were not measured.

## 3. Dependency and ownership observations

The manifest-level dependency graph is:

```text
layout_core (pure Dart)
  ├── layout_editor_core (pure Dart)
  │     ├── layout_editor (Flutter)
  │     └── layout_editor_flutter (Flutter; overlap to resolve)
  ├── layout_asset_library
  ├── layout_asset_processing
  │     ├── layout_asset_raster
  │     ├── layout_asset_vector
  │     ├── layout_asset_shape
  │     └── layout_asset_shape_preview
  ├── layout_archive
  │     └── layout_import
  ├── layout_asset_shape_editor (Flutter; depends on editor + shape)
  └── layout_collaboration (pure Dart)
```

This graph is grounded in inspected manifests and is intentionally incomplete where source imports or host composition have not been traced.

### Manifest and package-boundary risks

- **Flutter editor overlap:** `layout_editor` and `layout_editor_flutter` both depend on `layout_core` and `layout_editor_core`. The `layout_editor` README documents a substantial shared canvas and inspector surface; `layout_editor_flutter` has a much smaller source/test surface and no README in the inspected snapshot. Compare public exports, source overlap, tests and consumers before choosing one canonical package or a facade relationship.
- **Shape package-name mismatch:** `layout_asset_shape` declares `alhambra_layout_asset_shape`; the inspected `layout_asset_shape_editor` and `layout_asset_shape_preview` manifests refer to `alhambra_layout_shape` at the shape package path. Verify and correct the dependency/import names with `dart pub get` before migration.
- **SDK matrix:** pure-Dart packages declare Dart `^3.12.2`; Flutter package manifests have different Flutter lower bounds. Digit must establish a tested SDK/Flutter matrix rather than inheriting unreviewed constraints.
- **Workspace dependency graph:** all packages are path-oriented and unpublished. Transfer them as a coherent workspace slice; isolated copying will break relative dependencies.
- **Restaurant adapter:** `modules/fnb/ky_restaurant/pubspec.yaml` currently consumes `alhambra_layout_core` and `alhambra_layout_editor`. Preserve compatibility until its consumers and migration are verified.

## 4. Legacy and adjacent implementations

| Path | Current tree evidence | Migration disposition |
|---|---|---|
| `modules/digit/layout_builder/` | 118 tracked files; legacy models, providers, screens, services and widgets | Preserve as a compatibility/source reference until consumers and persisted formats are traced |
| `modules/tools/ky_layout_builder/` | 130 tracked files, including generated-template package wrapper | Inspect public barrel, dependency declarations and consumers; not a trusted package boundary yet |
| `modules/commerce/point_of_sales/cashier/` | Separate touch profiles, layout strategy, provider and runtime composition | POS runtime presentation remains owned by Commerce/POS |
| `modules/dashboard/ky_dashboard/` and dashboard plugin paths | Separate dashboard UI and application-shell composition | Dashboard extension owns widgets, responsive policy and data bindings |
| `modules/fnb/ky_restaurant/` | Restaurant physical-layout concepts and validation | Restaurant owns floor, area, table, seat, capacity, clearance and accessibility semantics |

The legacy builder is not the same thing as the newer generic editor. Its POS component catalog and renderer must not become a universal Digit node enum or renderer switch.

M0–M3 historical audits refer to earlier paths such as `modules/tools/layout_builder/` and `modules/tools/ky_layout_builder/lib/layout_builder/`. Their earlier 111-to-111 identical-blob comparison does not establish current identity: the current tree has evolved and the old comparison must not be reused as deletion authorization.

## 5. M0–M40 provenance

The source tree contains 41 milestone/architecture documents under `modules/digit/docs/`:

- **M0–M3:** foundation audit, contracts, consumer audit and architecture decisions.
- **M4–M8:** geometry, legacy compatibility, semantic view, immutable document editing and editor-core foundation.
- **M9–M17:** Flutter canvas, renderer extension points, resize, multi-select, alignment, arrange, layers and object management.
- **M18–M23:** canonical serialization, asset manifest, portable package, archive codec, import staging and asset library.
- **M24–M28:** asset processing, raster/vector/shape processing and preview hardening.
- **M29–M37:** shape editing, path editing, composite editing, stable part identity, edit transactions/version lineage, draft recovery and atomic publication.
- **M38–M40:** collaboration contracts, durable composite publication boundary and collaboration runtime session adapter.

The milestone documents are provenance, not proof that every API is present, every milestone is merged, or every test passes. Recheck exact source code and tests at the source commit used for each transfer.

### M40 scope boundary

M40 provides `LayoutCollaborationGateway` and `LayoutCollaborationSession`, including reconnect/revalidation and bounded duplicate-change suppression. It does not provide a concrete WebSocket provider, database, auth implementation, collaboration UI, CRDT/OT, offline merge or authorization bypass. Its milestone record says tests were authored but format, dependency resolution, analyzer and test execution were not run in that GitHub-only session.

### Verified source PR provenance

- [Alhambra PR #653](https://github.com/andalus-ai/alhambra/pull/653) is merged and adds calibrated physical image sizing (M14k). Its PR description says tests were authored but not run locally and no Actions run/status was reported for that head.
- [Alhambra PR #703](https://github.com/andalus-ai/alhambra/pull/703) is merged and adds the M15f seekable archive decoder input adapter. It explicitly excludes bounded decompressed staging, incremental SHA-256, output backpressure, cancellation and all-session rollback.

These are Alhambra source PRs, not Digit PRs. Preserve provenance links and do not report their tests as passing without new CI evidence.

## 6. Canonical target structure — naming deferred

Do not rename packages or create placeholder packages during D1. Transfer current boundaries intact first, then handle any namespace migration separately.

| Existing responsibility | Candidate Digit package ID (not yet created) | Decision |
|---|---|---|
| `alhambra_layout_core` | `digit_spatial_core` | Preserve API and codec behavior first |
| `alhambra_layout_editor_core` | `digit_editor_core` | Keep pure Dart |
| `alhambra_layout_editor` | `digit_editor_flutter` | Reconcile with `layout_editor_flutter` first |
| Asset manifest/library/processing/adapters | `digit_assets*` family | Keep contracts separate from raster/vector implementations |
| Archive/import | `digit_package_archive`, `digit_package_import` | Preserve staged validation and host-owned activation |
| Shape model/preview/editor | `digit_shape*` family | Keep model/preview pure Dart where possible; Flutter editor optional |
| Collaboration | `digit_collaboration` | Preserve host-neutral contracts |

These are naming candidates, not packages that currently exist in Digit.

## 7. Risks and gates before migration

1. Resolve the shape dependency mismatch and verify with `dart pub get`.
2. Decide whether `layout_editor` or `layout_editor_flutter` is canonical, or prove a clean facade/adapter relationship.
3. Capture formatter, analyzer and package test results using the intended Dart/Flutter toolchain.
4. Trace imports and runtime composition, including routes, providers, plugin registries and extension registration.
5. Inventory persisted JSON, storage keys, legacy export fixtures and real consumer samples. Canonical document v1 must not silently replace legacy POS payloads.
6. Trace asset references, binary package formats, archive limits, import staging and publication lifecycle.
7. Confirm M29–M40 public APIs and tests exist at the exact source commit selected for transfer.
8. Verify Restaurant extension compatibility against the chosen Digit package APIs.

### Migration safety rules

- Do not delete either legacy tree during D1.
- Do not change package IDs, schema IDs, public exports or serialized keys in the first source-transfer PR.
- Keep editor-node ID, domain-entity ID, asset ID, document ID and immutable asset-version reference distinct.
- Keep selection, viewport, gesture drafts, local history, collaboration presence and live operational state out of canonical layout documents.
- Keep POS, Dashboard and Restaurant semantics out of spatial core.
- Keep storage URLs, credentials, tenant authorization and signed URLs out of asset manifests/documents.
- Every transfer must record source repository/ref/commit, source/destination paths, public API diff, consumer list, fixture compatibility, test evidence and rollback path.

## 8. D1 outcome and next work

D1 establishes a source inventory and migration gates. It does not authorize source extraction and does not claim that the package graph compiles.

**D2 recommendation:** after the blockers are resolved or explicitly scoped, transfer a minimal pure-Dart vertical slice of `layout_core` with exact source provenance, existing tests and legacy/canonical codec fixtures. Keep all other packages in Alhambra until the first slice proves the workspace and compatibility strategy.

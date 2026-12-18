# D1 — Digit source and migration inventory

**Status:** repository-tree and source-manifest audit; migration is not yet authorized.  
**Source snapshot:** `andalus-ai/alhambra` `main`, tree `f489d89e4eef9e2074a83a73e3e888587979a6cd`.  
**Target snapshot:** Digit foundation branch `docs/digit-foundation-m0`; D1 branch is based on it.  
**Purpose:** establish a traceable baseline before moving implementation into `andalus-ai/digit`.

## 1. Executive findings

1. Alhambra already contains a substantial, separately packaged layout subsystem under `modules/digit/`. It is not a blank-slate implementation to recreate.
2. The source snapshot contains **14 Dart packages**, **126 Dart files**, **48 test files**, and **41 milestone/architecture documents** in that subsystem. These are repository-tree counts, not proof that all tests pass.
3. The package names and descriptions still use the Alhambra namespace, despite the source directory being `modules/digit/`. The target Digit repository must decide whether to preserve names temporarily for compatibility or perform a controlled namespace migration. Do not rename package IDs in the same change as source transfer.
4. There are two editor implementations to distinguish: a newer shared editor package set under `modules/digit/layout_*` and a legacy POS-oriented builder under `modules/digit/layout_builder/`, plus a generated-template package under `modules/tools/ky_layout_builder/`. They are not interchangeable.
5. The M0–M3 historical audits describe an earlier source snapshot and must be read as provenance, not treated as the current tree. In particular, M2's 111-file duplicate comparison concerns the older `modules/tools/layout_builder/` and nested `ky_layout_builder/lib/layout_builder/` trees at that audit snapshot. The current recursive tree has 118 files under `modules/digit/layout_builder/` and 130 under `modules/tools/ky_layout_builder/`; these counts do not establish current byte identity.
6. The M40 collaboration runtime adapter is present as a pure-Dart package contract, but its host transport, UI overlay, durable storage and authorization implementation are explicitly outside that package.

## 2. Current package inventory

All 14 manifests currently use `publish_to: none`, version `0.1.0`, and SDK constraint `^3.12.2`. Package IDs below are the actual manifest names, not proposed Digit names.

| Source directory | Actual package ID | Dart files | Test files | Main responsibility |
|---|---|---:|---:|---|
| `layout_core` | `alhambra_layout_core` | 29 | 12 | Pure-Dart geometry, documents, codecs, assets, portable package |
| `layout_editor_core` | `alhambra_layout_editor_core` | 13 | 5 | Framework-neutral viewport, selection, gestures, snapping, arrange |
| `layout_editor` | `alhambra_layout_editor` | 22 | 10 | Flutter canvas and editor presentation |
| `layout_editor_flutter` | `alhambra_layout_editor_flutter` | 4 | 1 | A second Flutter canvas/registry package; overlap requires reconciliation |
| `layout_archive` | `alhambra_layout_archive` | 5 | 1 | ZIP archive adapter |
| `layout_import` | `alhambra_layout_import` | 3 | 1 | Host-adaptable import staging lifecycle |
| `layout_asset_library` | `alhambra_layout_asset_library` | 3 | 1 | Provider-neutral asset catalog/reference lifecycle |
| `layout_asset_processing` | `alhambra_layout_asset_processing` | 3 | 1 | Processing jobs and rendition contracts |
| `layout_asset_raster` | `alhambra_layout_asset_raster` | 3 | 1 | Raster image processing adapter |
| `layout_asset_vector` | `alhambra_layout_asset_vector` | 3 | 1 | SVG sanitization/vector processing adapter |
| `layout_asset_shape` | `alhambra_layout_asset_shape` | 5 | 1 | Custom vector shape validation and canonical processing |
| `layout_asset_shape_preview` | `alhambra_layout_asset_shape_preview` | 4 | 1 | Raster preview for normalized shapes |
| `layout_asset_shape_editor` | `alhambra_layout_asset_shape_editor` | 24 | 10 | Optional Flutter shape/composite editing |
| `layout_collaboration` | `alhambra_layout_collaboration` | 5 | 2 | Transport-neutral presence, leases, changes and session adapter |

**Count caveat:** files are counted by tracked path suffix in the recursive Git tree. Generated files, code quality, coverage, compile success and runtime reachability were not measured in this inventory.

## 3. Dependency and ownership observations

The following graph is grounded in the inspected manifests. It is intentionally incomplete where package source imports or host composition have not yet been traced.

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

Manifest-level anomalies to resolve before any source move:

- `layout_asset_shape_preview/pubspec.yaml` depends on `alhambra_layout_shape` at `../layout_asset_shape`, while the inspected package manifest at that path declares `alhambra_layout_asset_shape`. This package-name mismatch is a likely dependency-resolution blocker and must be verified with `dart pub get` in a full checkout.
- `layout_editor` and `layout_editor_flutter` both expose canvas/registry functionality. The latter has no README in the snapshot and a much smaller source/test surface. Do not merge or delete either based only on names; compare public exports, imports, consumers and tests.
- `layout_asset_shape_editor` depends on the Flutter `layout_editor` package, so it is an optional Flutter extension, not part of the pure-Dart shape model.
- `layout_import` depends on `layout_archive`, while core portable-package contracts remain in `layout_core`. Keep archive/container I/O outside the core package.
- All packages are unpublished/path-oriented today. The current relative path graph must be retained or deliberately rewritten as one workspace change; isolated package copying will break dependencies.

## 4. Legacy and adjacent implementations

| Path | Current tree evidence | Migration disposition |
|---|---|---|
| `modules/digit/layout_builder/` | 118 tracked files, 111 Dart files, no package manifest or test directory | Legacy POS-centric builder; preserve as a compatibility/source reference until consumers and persisted formats are traced |
| `modules/tools/ky_layout_builder/` | 130 tracked files, 113 Dart files, one test file and a pubspec | Generated-template package wrapper; inspect barrel, dependency declarations and actual consumers; not a trusted package boundary yet |
| `modules/commerce/point_of_sales/cashier/` | Separate touch profiles, layout strategy, provider and runtime composition | POS runtime presentation remains owned by Commerce/POS |
| `modules/dashboard/ky_dashboard/` and dashboard plugin paths | Separate dashboard screen/widget and application-shell composition | Dashboard extension owns widgets, responsive policy and data bindings |
| `modules/fnb/ky_restaurant/` and restaurant layout docs | Restaurant physical-layout concepts and validation docs | Restaurant owns floor, area, table, seat, capacity, clearance and accessibility semantics |

The legacy editor must not be treated as the same thing as the newer generic editor. Its component catalog and renderer contain POS concepts and must not become a universal Digit node enum or renderer switch.

## 5. M0–M40 provenance

The source tree contains the M0–M40 implementation documents under `modules/digit/docs/` (41 documents including M0–M3 and M4–M40). Use them as a milestone evidence index:

- **M0–M3:** foundation audit, contracts, consumer audit and architecture decisions.
- **M4–M8:** geometry, legacy compatibility, semantic view, immutable document editing and editor-core foundation.
- **M9–M17:** Flutter canvas, renderer extension points, resize, multi-select, alignment, arrange, layers and object management.
- **M18–M23:** canonical serialization, asset manifest, portable package, archive codec, import staging and asset library.
- **M24–M28:** asset processing, raster/vector/shape processing and preview hardening.
- **M29–M37:** shape editing, path editing, composite editing, stable part identity, edit transactions/version lineage, draft recovery and atomic publication.
- **M38–M40:** collaboration contracts, durable composite publication boundary and collaboration runtime session adapter.

M40's package provides `LayoutCollaborationGateway` and `LayoutCollaborationSession`, including reconnect/revalidation and bounded duplicate-change suppression. It does **not** supply a concrete WebSocket provider, database, auth implementation, collaboration UI, CRDT/OT, offline merge or authorization bypass. Its own milestone record says tests were authored but Dart format, dependency resolution, analyzer and test execution were not run in that GitHub-only session.

## 6. Canonical target structure — decision deferred

Do not rename packages or create placeholder packages during D1. First transfer the current boundaries intact into a Digit workspace, then split/rename in separately reviewable changes if needed.

| Existing package responsibility | Candidate Digit package ID (not yet created) | Decision |
|---|---|---|
| `alhambra_layout_core` | `digit_spatial_core` | Preserve API and codec behavior first; package rename only after compatibility plan |
| `alhambra_layout_editor_core` | `digit_editor_core` | Keep pure Dart |
| `alhambra_layout_editor` | `digit_editor_flutter` | Reconcile with existing `layout_editor_flutter` first |
| Asset manifest/library/processing/adapters | `digit_assets*` family | Keep provider-neutral contracts separate from raster/vector implementations |
| Archive/import | `digit_package_archive`, `digit_package_import` | Preserve staged validation and host-owned activation |
| Shape model/preview/editor | `digit_shape*` family | Keep model/preview pure Dart where possible; Flutter editor optional |
| Collaboration | `digit_collaboration` | Preserve host-neutral contracts; UI and transport remain optional adapters |

These are naming candidates only. They are not claims about packages that exist in Digit.

## 7. Risks and gates before migration

### Blocking or high-priority

1. Resolve the shape-preview package dependency mismatch.
2. Decide whether `layout_editor` or `layout_editor_flutter` is canonical, or whether one is a compatibility facade. Prove with import and export comparison.
3. Capture full dependency resolution, formatter, analyzer and package test results in a checkout using the project's intended Flutter/Dart toolchain.
4. Trace imports and runtime composition for all editor packages, including application routes, providers, plugin registries and extension registration.
5. Inventory persisted JSON, storage keys, legacy export fixtures and real consumer samples. Canonical document v1 must not silently replace legacy POS payloads.
6. Trace asset references, binary package formats, archive limits, import staging and publication lifecycle before moving asset code.
7. Confirm all M29–M40 public APIs and tests are present at the exact source commit being transferred; the milestone docs alone are not sufficient evidence.

### Migration safety rules

- Do not delete either legacy tree in D1.
- Do not change package IDs, schema IDs, public exports or serialized keys in the first source-transfer PR.
- Do not conflate editor-node ID, domain entity ID, asset ID, document ID or immutable asset-version reference.
- Do not move selection, viewport, gesture drafts, local history, collaboration presence or live operational state into canonical persisted layout documents.
- Do not move POS, Dashboard or Restaurant semantics into spatial core.
- Do not put storage URLs, credentials, tenant authorization or signed URLs in asset manifests/documents.
- Every move requires source and destination paths, exact source commit, public API diff, consumer list, fixture compatibility, test evidence and rollback path.

## 8. D1 outcome and next work

D1 establishes a baseline inventory and identifies migration gates. It does not authorize source extraction and does not claim that the package graph compiles.

**Next milestone D2:** create the Digit workspace/package skeleton only after the D1 blockers are resolved or explicitly scoped. The first code transfer should be a minimal, pure-Dart vertical slice of `layout_core` with exact source provenance, existing tests and legacy/canonical codec fixtures. Keep all other packages in Alhambra until that slice proves the workspace and compatibility strategy.

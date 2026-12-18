# Digit source and provenance inventory (D1)

**Status:** repository/source audit; no source packages migrated.  
**Target:** `andalus-ai/digit`  
**Source snapshot:** `andalus-ai/alhambra` default branch, inspected 2026-12-18.  
**Foundation dependency:** Digit PR #1, `docs/digit-foundation-m0`.  
**Purpose:** establish what exists, where it lives, what can be reused, and what must be resolved before package migration.

## 1. Executive decision

The Alhambra repository already contains a substantial Digit implementation under `modules/digit/`. It is not a clean, single package: it consists of a pure-Dart spatial/document core, editor interaction and Flutter layers, optional asset packages, archive/import support, collaboration contracts, and a retained legacy `layout_builder` tree.

**Do not bulk-copy the source tree.** Migrate the reusable packages selectively after package-boundary reconciliation, dependency validation, consumer tracing, and compatibility characterization.

Digit's identity remains domain-neutral. Restaurant is the first domain extension; factory, parking, warehouse, campus and other domains must reuse the same spatial foundation while owning their own asset catalogs, semantics, validation and operational integrations.

No code from Alhambra has been copied into this repository as part of D1.

## 2. Repository and provenance status

| Item | Observed state |
|---|---|
| Digit repository | New canonical repository; default branch `main` |
| Main branch at audit | Initial placeholder commit only |
| Foundation PR | [PR #1](https://github.com/andalus-ai/digit/pull/1), open draft, documentation-only |
| D1 branch | `docs/digit-source-inventory-d1`, based on the foundation PR branch |
| Alhambra source | Existing implementation and milestone history under `modules/digit/` |
| Migration state | No source package migration verified |
| CI/test state | No Digit Dart/Flutter package tests exist to run yet |

The Digit PR #1 branch establishes the product identity, AGENTS.md, architecture and roadmap. It explicitly leaves source inventory and package selection to D1. This document fulfills that audit step without implying code migration.

## 3. Current source package inventory

All paths below are in the Alhambra source repository, not yet in Digit.

| Source package path | Declared package | Responsibility / current role | Migration direction |
|---|---|---|---|
| `modules/digit/layout_core` | `alhambra_layout_core` | Pure-Dart geometry, immutable document/node contracts, legacy and canonical codecs, asset metadata, portable package model | First canonical foundation candidate |
| `modules/digit/layout_editor_core` | `alhambra_layout_editor_core` | Framework-neutral viewport, selection, snapping, arrange and gesture primitives | Migrate after core |
| `modules/digit/layout_editor_flutter` | `alhambra_layout_editor_flutter` | Optional Flutter canvas/presentation layer over core and editor_core | Review public API and overlap before selection |
| `modules/digit/layout_editor` | `alhambra_layout_editor` | Flutter editor canvas, renderer registry, inspectors, image/crop/calibration and rotation interactions | Overlaps the intended Flutter editor boundary; compare before migration |
| `modules/digit/layout_asset_library` | `alhambra_layout_asset_library` | Provider-neutral asset catalog, collection and reference lifecycle contracts | Optional asset capability |
| `modules/digit/layout_asset_processing` | `alhambra_layout_asset_processing` | Provider-neutral processing jobs and immutable rendition contracts | Optional asset capability |
| `modules/digit/layout_asset_raster` | `alhambra_layout_asset_raster` | Raster processing adapter using the Dart image package | Optional adapter |
| `modules/digit/layout_asset_vector` | `alhambra_layout_asset_vector` | SVG sanitization and vector processing adapter | Optional adapter; security review required |
| `modules/digit/layout_asset_shape` | `alhambra_layout_asset_shape` | Normalized custom vector-shape validation and processing contracts | Optional shape capability |
| `modules/digit/layout_asset_shape_editor` | `alhambra_layout_asset_shape_editor` | Flutter shape editing integration | Optional editor extension; manifest needs correction |
| `modules/digit/layout_asset_shape_preview` | `alhambra_layout_asset_shape_preview` | Raster preview generation for normalized shapes | Optional adapter |
| `modules/digit/layout_archive` | `alhambra_layout_archive` | ZIP container codec, bounded archive preflight and seekable decoder input | Optional portable archive capability |
| `modules/digit/layout_import` | `alhambra_layout_import` | Host-adaptable import staging lifecycle | Optional import capability |
| `modules/digit/layout_collaboration` | `alhambra_layout_collaboration` | Transport-neutral presence, edit lease, fencing and collaboration session contracts | Optional collaboration capability |

### 3.1 Observed package dependency graph

The inspected manifests declare these path dependencies:

- `layout_editor_core -> layout_core`
- `layout_editor_flutter -> layout_core + layout_editor_core`
- `layout_editor -> layout_core + layout_editor_core`
- `layout_asset_library -> layout_core`
- `layout_asset_processing -> layout_core`
- `layout_asset_raster -> layout_core + layout_asset_processing + image`
- `layout_asset_vector -> layout_core + layout_asset_processing + xml`
- `layout_asset_shape -> layout_core + layout_asset_processing`
- `layout_asset_shape_preview -> layout_core + layout_asset_processing + shape + image`
- `layout_asset_shape_editor -> layout_core + layout_editor + shape`
- `layout_archive -> layout_core + archive`
- `layout_import -> layout_archive`
- `layout_collaboration -> layout_core`

This is a manifest-level inventory, not a successful dependency-resolution result. A full checkout and `dart pub get` are still required.

### 3.2 Package-boundary issues

1. **Two Flutter editor packages:** `layout_editor` and `layout_editor_flutter` both depend on `layout_core` and `layout_editor_core`. The `layout_editor` README documents a substantial shared canvas and inspector surface. Do not migrate both as separate editor engines. Compare their public barrels, source overlap, tests and downstream consumers, then choose one implementation package or prove a clean facade/adapter relationship.
2. **Shape dependency naming mismatch:** `layout_asset_shape` declares package name `alhambra_layout_asset_shape`, while `layout_asset_shape_editor` and `layout_asset_shape_preview` declare dependency key `alhambra_layout_shape` for that path. Resolve the manifest/import name consistently before migration and verify with pub resolution.
3. **SDK constraint alignment:** the pure-Dart packages declare Dart `^3.12.2`; Flutter editor manifests currently use different Flutter lower bounds (`>=3.0.0` and `>=3.3.0`). Digit must define one tested SDK/Flutter support matrix rather than inheriting these bounds unreviewed.
4. **Legacy builder remains:** `modules/digit/layout_builder/` is still present as a large older editor implementation. It must be treated as a legacy/consumer source to characterize, not copied into a third editor tree.
5. **Restaurant adapter compatibility:** `modules/fnb/ky_restaurant/pubspec.yaml` currently depends on `alhambra_layout_core` and `alhambra_layout_editor`. Package rename or relocation requires an explicit compatibility adapter and a verified consumer migration; do not break the existing host by changing names in isolation.

## 4. Legacy and domain-owned source

### 4.1 Legacy editor source

`modules/digit/layout_builder/` remains in Alhambra and contains legacy models, providers, screens, services and widgets. Its responsibilities overlap parts of the newer package set. Earlier M0–M3 audits documented duplicate source trees and a POS-oriented renderer/catalog. Later source organization moved the newer Digit packages under `modules/digit/`; older audit documents may still refer to historical paths such as `modules/tools/layout_builder` and `modules/tools/ky_layout_builder`.

Treat milestone documents as dated evidence. Always validate their paths and claims against the current source tree before migration.

### 4.2 Restaurant domain source

Restaurant spatial semantics live with the Restaurant capability, notably `modules/fnb/ky_restaurant/`. The package currently consumes the shared layout packages through Alhambra package names. Restaurant owns venue/floor/area/table/seat semantics, physical constraints, domain identity and validation. Reservation, POS, kitchen and other operational workflows remain with their owning capabilities.

The Digit core must not absorb Restaurant-specific business entities or workflows. The Restaurant extension should map editor-node IDs to canonical Restaurant entity IDs without conflating them.

### 4.3 Other domains

No equivalent production-ready Factory or Parking extension was established by this inventory. They remain future domain packs, not reasons to pre-build speculative universal business entities. Their future packages should reuse spatial core and contribute their own schemas, catalogs, renderers, validators and runtime adapters.

## 5. Milestone documentation inventory

The Alhambra source contains a continuous set of Digit/layout-builder milestone documents:

- `modules/digit/docs/LAYOUT_BUILDER_FOUNDATION_AUDIT_M0.md`
- `modules/digit/docs/LAYOUT_BUILDER_CONTRACTS_M1.md`
- `modules/digit/docs/LAYOUT_BUILDER_CONSUMER_AUDIT_M2.md`
- `modules/digit/docs/LAYOUT_BUILDER_ARCHITECTURE_M3.md`
- `modules/digit/docs/LAYOUT_BUILDER_IMPLEMENTATION_M4.md` through `LAYOUT_BUILDER_IMPLEMENTATION_M40.md`

The inventory confirms **41 milestone documents (M0–M40)**. They are provenance and design/implementation records; their presence does not prove every milestone is complete, merged, tested or migrated into Digit.

Key source decisions and delivered capabilities that should be preserved and revalidated:

| Area | Source evidence / decision | Digit migration note |
|---|---|---|
| M0–M3 architecture | Separate neutral layout core, optional editor and domain-owned POS/Dashboard/Restaurant extensions; preserve unknown kinds and legacy payloads | Retain the separation; revise terminology and package names for Digit |
| Spatial identity | Editor node ID is distinct from domain entity ID and asset ID | Mandatory invariant |
| Restaurant spatial model | Venue/floor/area/table/seat hierarchy, schema-v1 codec and validation | First domain extension; do not move into core |
| Editor extension system | Editor-instance-scoped renderer registration and Restaurant renderers/palette/inspector | Reuse one extension registry; no universal POS enum |
| Editing/validation | Typed patches/commands, local history, semantic command boundaries and non-mutating spatial validation | Host owns auth, durable transactions, audit and publication |
| Image and shape assets | Versioned metadata, normalized vector shapes, import policy, previews, crop, calibration, physical sizing and rotation interactions | Preserve immutable asset-version references and host-side media security |
| Portable packages | Versioned package index, explicit asset usage, ZIP preflight, seekable input stream and import staging boundaries | Do not claim a complete bounded-memory streaming importer |
| Layers and composites | Visibility/locking, atomic reorder, shape editing and stable composite-part IDs | Verify canonical serialization compatibility before relying on persistence |
| Collaboration | Presence, edit leases, fencing, conflict and publication contracts/runtime adapter | Host still enforces authorization and atomic publication |

### 5.1 Verified recent source PR provenance

- [Alhambra PR #653](https://github.com/andalus-ai/alhambra/pull/653) is merged. It adds calibrated physical image sizing (M14k); tests were authored but the PR description says they were not run locally and no Actions run/status was reported for that head.
- [Alhambra PR #703](https://github.com/andalus-ai/alhambra/pull/703) is merged. It adds the M15f seekable archive decoder input adapter. Its own scope explicitly excludes bounded decompressed staging, incremental SHA-256, output backpressure, cancellation and all-session rollback.

These are Alhambra source PRs, not Digit PRs. Preserve the provenance links when migrating the relevant code. Do not represent their tests as passing unless new CI evidence confirms that.

## 6. Migration classification and order

| Priority | Candidate | Gate before migration |
|---|---|---|
| D2a | `layout_core` | Characterization fixtures for legacy/canonical codecs, geometry and unknown extension payloads; package API review |
| D2b | `layout_editor_core` | Pure-Dart dependency boundary and deterministic gesture/history tests |
| D2c | One Flutter editor package | Resolve the two-package overlap; mobile touch, accessibility, rendering and responsive widget tests |
| D2d | Asset contracts/library | Stable asset/version identity, schema compatibility and no storage URL/credential leakage |
| D2e | Optional raster/vector/shape processors | Correct package names; hostile-input limits, sanitization and isolated processing boundary |
| D2f | Archive/import | Revalidate M15a–M15f, ZIP preflight and source ownership; implement bounded output staging separately |
| D2g | Collaboration | Verify fencing, lease expiry, host authorization and atomic publication integration |
| D3 | Restaurant extension | Consumer trace, stable table/seat identity, mm geometry, validation and host compatibility |
| Later | Factory/Parking and optional 3D/runtime | Demonstrate concrete reuse of core before adding domain-specific packages |

Do not migrate `layout_builder` wholesale. Do not move POS, Dashboard or Restaurant business logic into the spatial core. Do not create every proposed Digit package as an empty placeholder.

## 7. Outstanding evidence required

D1 is a source inventory, not a complete consumer migration authorization. The following work remains:

1. Full-checkout import/dependency graph and consumer search for every source package and legacy tree.
2. Trace public exports, route registrations, providers, host composition and generated code.
3. Locate all persisted layout keys, database records, templates, imports/exports and version-history payloads.
4. Capture golden fixtures from real consumers and characterize legacy/canonical round trips, unknown kinds and malformed data.
5. Resolve the editor package overlap and shape package manifest mismatch.
6. Establish a Digit package workspace, SDK constraints and CI for pure-Dart and Flutter packages.
7. Run formatter, `dart pub get`, analyzer, unit/widget tests and relevant host integration tests in a supported checkout.
8. Verify Restaurant extension compatibility against the selected Digit package names and APIs.

## 8. Validation record

- Alhambra recursive Git tree inspected; `modules/digit/` package and milestone-document paths inventoried.
- Targeted source READMEs and package manifests inspected.
- Alhambra PR #653 and #703 metadata/status inspected.
- Digit PR #1 and branch state inspected.
- Full local checkout, dependency resolution, formatter, analyzer, Dart tests, Flutter tests and runtime integration tests: **not run**.
- Source migration, package renaming and persisted schema changes: **not performed**.

D1 is complete as a documented repository/source inventory. D2 remains blocked on the explicit package-boundary, compatibility and test gates above.


## 9. Exact tree-count baseline

The recursive Alhambra tree snapshot used for the detailed package count has tree SHA `f489d89e4eef9e2074a83a73e3e888587979a6cd`.

| Measure | Count |
|---|---:|
| Dart packages with a `pubspec.yaml` under `modules/digit/` | 14 |
| Dart files across those packages (including tests) | 126 |
| Test files matching `test/**/_test.dart` | 48 |
| Milestone documents M0–M40 | 41 |

These are tracked-path counts only. They do not establish dependency resolution, analyzer success, test pass rate, coverage or runtime integration.

The package-level source/test breakdown from the same tree is:

| Package directory | Dart files | Test files |
|---|---:|---:|
| `layout_core` | 29 | 12 |
| `layout_editor_core` | 13 | 5 |
| `layout_editor` | 22 | 10 |
| `layout_editor_flutter` | 4 | 1 |
| `layout_archive` | 5 | 1 |
| `layout_import` | 3 | 1 |
| `layout_asset_library` | 3 | 1 |
| `layout_asset_processing` | 3 | 1 |
| `layout_asset_raster` | 3 | 1 |
| `layout_asset_vector` | 3 | 1 |
| `layout_asset_shape` | 5 | 1 |
| `layout_asset_shape_preview` | 4 | 1 |
| `layout_asset_shape_editor` | 24 | 10 |
| `layout_collaboration` | 5 | 2 |

## 10. Current-path reconciliation

The current recursive tree has 118 tracked files (111 Dart files) under `modules/digit/layout_builder/`, and 130 tracked files (113 Dart files) under `modules/tools/ky_layout_builder/`. This differs from the earlier M2 audit's historical comparison of `modules/tools/layout_builder/` with the nested `ky_layout_builder/lib/layout_builder/` subtree. The M2 result of 111 byte-identical files remains historical evidence for that snapshot only; it must not be generalized to the current paths without a fresh hash comparison.

The shape package mismatch affects both `layout_asset_shape_editor` and `layout_asset_shape_preview`: both manifests refer to `alhambra_layout_shape` at the shape package path, while the package declares `alhambra_layout_asset_shape`. Resolve both references together and validate source imports before the first package transfer.

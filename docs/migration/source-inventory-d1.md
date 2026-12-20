# Digit source and provenance inventory — D1

**Status:** historical Alhambra provenance inventory, now superseded for target-repository presence by the D2 audit. Digit already contains a carried-forward implementation; do not describe the target as empty or awaiting its first code transfer.  
**Source:** `andalus-ai/alhambra`, `main`, recursive tree `f489d89e4eef9e2074a83a73e3e888587979a6cd`.  
**Target:** `andalus-ai/digit`, branch `docs/digit-source-inventory-d1`.

## 1. Executive decision

Alhambra already contains a substantial layout subsystem under `modules/digit/`. Digit should carry this implementation forward selectively, not recreate it and not bulk-copy it. D1 inventories source boundaries and migration risks; it does not authorize source extraction or deletion.

The historical Alhambra source snapshot contains **14 packages**, **126 Dart files**, **48 test files**, and **41 M0–M40 milestone documents** under `modules/digit/`. These are source-snapshot counts, not counts for the current Digit repository and not build or test results.

### Current Digit target snapshot (2026-12-18)

The current `andalus-ai/digit` `main` tree is a real implementation, not an empty shell: it contains **15 Dart package manifests**, **119 Dart library files**, and **49 Dart test files** across the package directories (tracked-path counts from tree `5baea7eff4b0d37608ee81e1d7c26c6858e4fc52`). Top-level packages include `digit_core`, `digit_editor_core`, `digit_editor`, `digit_editor_flutter`, `digit_collaboration`, asset packages, `digit_archive`, `digit_import`, and `digit_studio`. `digit_builder` is present as a directory but is not counted as a Dart package because no `pubspec.yaml` was found in the root tree listing.

The target package IDs currently retain the `alhambra_digit_*` namespace in most packages. Preserve this compatibility state while the source provenance and consumers are verified; do not rename packages as part of a dependency repair.

## 2. Package inventory

The historical source manifests use package IDs in the `alhambra_layout_*` namespace. The current Digit target has carried-forward package IDs mostly in the `alhambra_digit_*` namespace, version `0.1.0`, `publish_to: none`, and Dart SDK `^3.12.2` for core packages. Keep source IDs and target IDs distinct in provenance records; do not assume a package rename is complete merely because its directory was renamed.

| Directory | Actual package ID | Dart files | Tests | Responsibility |
|---|---|---:|---:|---|
| `layout_core` | `alhambra_layout_core` | 29 | 12 | Pure-Dart geometry, immutable documents, legacy/canonical codecs, asset metadata and portable packages |
| `layout_editor_core` | `alhambra_layout_editor_core` | 13 | 5 | Framework-neutral viewport, selection, snapping, gestures and arrange |
| `layout_editor` | `alhambra_layout_editor` | 22 | 10 | Flutter canvas, renderer registry, inspectors and image editing |
| `layout_editor_flutter` | `alhambra_layout_editor_flutter` | 4 | 1 | Second Flutter canvas/registry package; overlap unresolved |
| `layout_archive` | `alhambra_layout_archive` | 5 | 1 | ZIP archive adapter |
| `layout_import` | `alhambra_layout_import` | 3 | 1 | Host-adaptable import staging |
| `layout_asset_library` | `alhambra_layout_asset_library` | 3 | 1 | Asset catalog and reference lifecycle |
| `layout_asset_processing` | `alhambra_layout_asset_processing` | 3 | 1 | Processing jobs and rendition contracts |
| `layout_asset_raster` | `alhambra_layout_asset_raster` | 3 | 1 | Raster processing adapter |
| `layout_asset_vector` | `alhambra_layout_asset_vector` | 3 | 1 | SVG sanitization and vector processing |
| `layout_asset_shape` | `alhambra_layout_asset_shape` | 5 | 1 | Custom vector shape validation/processing |
| `layout_asset_shape_preview` | `alhambra_layout_asset_shape_preview` | 4 | 1 | Raster shape previews |
| `layout_asset_shape_editor` | `alhambra_layout_asset_shape_editor` | 24 | 10 | Optional Flutter shape/composite editor |
| `layout_collaboration` | `alhambra_layout_collaboration` | 5 | 2 | Provider-neutral presence, leases, fencing and session adapter |

## 3. Manifest dependency graph

Inspected manifest edges:

```text
layout_core
  ├── layout_editor_core
  │     ├── layout_editor
  │     └── layout_editor_flutter   [overlap review]
  ├── layout_asset_library
  ├── layout_asset_processing
  │     ├── layout_asset_raster
  │     ├── layout_asset_vector
  │     ├── layout_asset_shape
  │     └── layout_asset_shape_preview
  ├── layout_archive
  │     └── layout_import
  ├── layout_asset_shape_editor    [Flutter; depends on layout_editor + shape]
  └── layout_collaboration
```

This graph is manifest-derived only. It does not replace import, consumer, route, provider, generated-code or runtime-composition tracing.

### Manifest issues

1. **Target shape package-name mismatch (D2 repair):** Digit's `digit_asset_shape` manifest declares `alhambra_digit_asset_shape`, while `digit_asset_shape_editor` and `digit_asset_shape_preview` referred to `alhambra_digit_shape` at the local shape path. D2 corrects both path dependency names to `alhambra_digit_asset_shape`; dependency resolution still needs to be run in a Dart/Flutter environment.
2. **Two Flutter editor packages:** `layout_editor` and `layout_editor_flutter` both depend on core/editor_core and expose canvas/registry APIs. Compare exports, source overlap, tests and consumers before choosing one or defining a facade relationship.
3. **SDK constraints:** pure-Dart packages declare Dart `^3.12.2`; Flutter package lower bounds differ. Digit must define a tested Dart/Flutter support matrix.
4. **Path dependencies:** packages are currently unpublished and use relative path dependencies. Transfer the workspace coherently; do not copy packages individually and leave broken paths.
5. **Restaurant consumer:** Restaurant currently consumes shared layout packages under Alhambra package IDs. Package moves/renames require an explicit adapter and consumer migration.

## 4. Legacy and domain-owned source

| Source path | Current tree evidence | Disposition |
|---|---|---|
| `modules/digit/layout_builder/` | 118 tracked files, 111 Dart files, no pubspec/test directory | Legacy builder; characterize consumers and persisted formats; do not bulk-copy |
| `modules/tools/ky_layout_builder/` | 130 tracked files, 113 Dart files, one test file and a pubspec | Generated-template wrapper with nested implementation; not a trusted package boundary |
| `modules/commerce/point_of_sales/cashier/` | Separate touch profiles, layout strategy/provider and runtime composition | POS runtime layout remains Commerce/POS-owned |
| `modules/dashboard/ky_dashboard/` and dashboard plugins | Dashboard widgets/screens and application-shell composition | Dashboard extension owns its widgets, responsive policy and bindings |
| `modules/fnb/ky_restaurant/` | Restaurant spatial domain and consumers of shared layout packages | Restaurant owns venue/floor/area/table/seat, physical constraints and validation |

The older M0–M3 audits describe historical paths and snapshots. M2's 111-file byte-identical comparison applies to `modules/tools/layout_builder/` and the nested `ky_layout_builder/lib/layout_builder/` at that audit snapshot. Current path counts above do not prove current byte identity.

## 5. M0–M40 provenance

The source tree contains 41 milestone documents: M0–M3 architecture/audits and M4–M40 implementation records.

- **M0–M3:** shared foundation, contract boundaries, consumer audit and package ownership.
- **M4–M8:** geometry, legacy compatibility, semantic view, immutable document editing and editor-core foundation.
- **M9–M17:** Flutter canvas, renderer extension points, resize, multi-select, alignment, arrange, layers and object management.
- **M18–M23:** canonical serialization, asset manifest, portable package, ZIP codec, import staging and asset library.
- **M24–M28:** asset processing, raster/vector/shape adapters and preview hardening.
- **M29–M37:** shape/path/composite editing, stable part identity, edit transactions/version lineage, draft recovery and atomic publication.
- **M38–M40:** collaboration contracts, durable composite publication and collaboration runtime session adapter.

M40 supplies `LayoutCollaborationGateway` and `LayoutCollaborationSession` for presence, change streams, edit leases, reconnect and revalidation. It does not provide concrete transport, database, auth, Flutter UI, CRDT/OT or offline merge. Its milestone doc states tests were authored but formatter, dependency resolution, analyzer and test execution were not run in that GitHub-only session.

## 6. Migration order

| Order | Candidate | Required gate |
|---|---|---|
| D2a | `layout_core` | Preserve package ID and schema IDs; characterize legacy/canonical codec fixtures, unknown fields and geometry behavior |
| D2b | `layout_editor_core` | Prove pure-Dart boundary and deterministic gesture/history tests |
| D2c | One Flutter editor package | Resolve editor package overlap; validate mobile touch, accessibility, renderers and responsive behavior |
| D2d | Asset contracts/library | Stable asset/version identity; no URLs, paths or credentials in core |
| D2e | Raster/vector/shape adapters | Fix package IDs; review hostile-input limits and SVG sanitization |
| D2f | Archive/import | Revalidate ZIP preflight, resource limits and staged activation boundaries |
| D2g | Collaboration | Verify host auth, lease fencing, server time and atomic publication integration |
| D3 | Restaurant extension | Trace consumers, stable table/seat identity, physical units and host compatibility |
| Later | Factory/Parking/3D/runtime | Add only after concrete shared-core reuse is demonstrated |

## 7. Required evidence before source transfer

- Full import/dependency graph and consumer search for each package and legacy tree.
- Public barrel/export, route registration, provider scope, generated-code and runtime composition trace.
- Persisted layout keys, database records, templates, import/export samples and version-history payloads.
- Golden fixtures from real consumers, including unknown kinds, unknown fields, malformed input and round trips.
- Resolution of the editor overlap and shape package-name mismatch.
- Digit workspace, SDK matrix and CI for pure-Dart and Flutter packages.
- Formatter, `dart pub get`, analyzer, unit/widget tests and relevant host integration tests.
- Exact source commit and per-package source path/API/test inventory recorded for each transfer.

## 8. Non-negotiable migration safeguards

- Do not delete either legacy tree during D1/D2.
- Do not rename package IDs, schema IDs, public exports or serialized keys in the first transfer.
- Keep editor-node ID, domain-entity ID, asset ID, document ID and immutable asset-version reference distinct.
- Keep selection, viewport, gesture drafts, local history, presence and live operational state out of canonical layout documents.
- Keep POS, Dashboard and Restaurant semantics out of spatial core.
- Keep storage URLs, credentials, tenant authorization and signed URLs out of asset manifests/documents.
- Every transfer must include provenance, API diff, consumer list, fixture compatibility, test evidence and rollback plan.

## 9. Validation record

- Recursive Alhambra Git tree and targeted package manifests, READMEs, barrels and M0–M40 docs inspected.
- Package/tree counts are tracked-path counts only.
- Full local checkout, `dart pub get`, formatter, analyzer, Dart tests, Flutter tests and runtime integration tests: **not run**.
- Source migration, package renaming and persisted schema changes: **not performed**.

D1 remains the historical Alhambra provenance baseline. D2 is now an in-place reconciliation of the existing Digit implementation, not a first-time source transfer. Remaining gates include editor-package overlap, consumer/persistence trace, workspace/SDK validation and executable test evidence.

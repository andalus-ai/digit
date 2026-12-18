# Layout builder consumer and compatibility audit M2

**Status:** source/consumer audit; extraction is not yet authorized.  
**Snapshot:** `main`, 2026-12-15.  
**Scope:** `modules/tools/digit_builder`, `modules/tools/ky_digit_builder`, Dashboard layout composition, POS layout configuration, and Restaurant spatial ownership.

## Executive decision

The two layout-builder source trees are not merely similar: the complete tracked source subtrees are byte-identical at this snapshot. This establishes a strong duplicate-source finding, but it does not establish which path is canonical or prove that deleting one path is safe.

Do **not** extract, move, rename or delete either tree in M2. The nested `ky_digit_builder` package is still generated-template scaffolding, and its adapter imports an unresolved `ky_builder_shared` package. The repository-wide consumer and persistence graph is not yet verified. The safe next action is to establish an owning package boundary and characterize the legacy serialization/consumer behavior before the first code move.

## 1. Full source-tree comparison

Compared every tracked blob below the two source roots using the recursive Git tree:

| Measure | Result |
|---|---:|
| `modules/tools/digit_builder/` tracked files | 111 |
| `modules/tools/ky_digit_builder/lib/digit_builder/` tracked files | 111 |
| Relative paths present in both | 111 |
| Identical Git blob hashes | 111 |
| Different files | 0 |
| Files present only in either tree | 0 |

All 111 paired files have identical Git blob hashes. This supersedes the M0 sampled-file comparison. The two trees currently represent one duplicated implementation, not two independently evolved implementations.

**Important:** identical source bytes do not prove equivalent import paths, package visibility, generated code, routes, provider scopes, persistence keys or downstream consumers. Do not treat this result alone as deletion authorization.

## 2. Package-boundary findings

The nested package at `modules/tools/ky_digit_builder/` is not a supported public package yet:

- `pubspec.yaml` still describes a generated Flutter package at version `0.0.1`; runtime dependencies are absent apart from Flutter.
- `lib/ky_digit_builder.dart` exports only the generated `Calculator` example.
- `test/ky_digit_builder_test.dart` tests only that Calculator scaffold.
- The actual implementation is nested below `lib/digit_builder/` and is not exposed by the public barrel.
- Both duplicated adapter files import `package:ky_builder_shared/ky_builder_shared.dart`.
- No `ky_builder_shared` package path exists in the recursive repository tree, and the `ky_digit_builder` manifest does not declare it.

The adapter also performs lossy fallback behavior: an unknown shared layout mechanism (`flexFlow`) maps to `freeform`, and a shared component kind is resolved through the POS `ComponentTypeX.fromKey` catalog. That is unsuitable as a neutral, forward-compatible shared boundary. Unknown extension kinds must remain opaque or become an explicit unsupported state; they must not be silently coerced to a POS type.

No guessed package dependency should be added. First establish whether `ky_builder_shared` was an unpublished workspace package, an external dependency, or a stale abandoned integration.

## 3. Consumer and adjacent-domain inventory

The repository tree confirms several distinct layout concepts that must not be conflated:

### Layout editor source

- `modules/tools/digit_builder/` — source-only legacy tree.
- `modules/tools/ky_digit_builder/` — nested Flutter package with a byte-identical copy of the editor sources.

The GitHub code-search endpoint returned no matches for the queried package names while reporting incomplete results, despite the known adapter import. Therefore code search cannot be used as proof that no consumers exist. A complete source dependency graph and full-checkout grep remain outstanding.

### POS runtime layout

POS already has a separate runtime layout/configuration model:

- `modules/commerce/point_of_sales/cashier/states/pos_digit_provider.dart`
- `modules/commerce/point_of_sales/cashier/states/pos_digit_strategy.dart`
- `modules/commerce/point_of_sales/cashier/widgets/pos_layouts.dart`
- `modules/commerce/point_of_sales/cashier/models/pos_touch_digit_profile.dart`
- `modules/commerce/point_of_sales/cashier/experiences/default_pos_touch_digit_profiles.dart`

These describe cashier presentation strategies, touch profiles, and POS workflow composition. They are not proof that the visual layout-builder editor is consumed by POS. Keep these runtime contracts separate; integrate only through an explicit POS editor extension/adapter after its actual consumers and persistence are traced.

### Dashboard

Dashboard has multiple existing concepts:

- `modules/dashboard/ky_dashboard/` — legacy dashboard UI package with phone/medium/large screen variants and dashboard widgets.
- `alhambra/lib/layouts/dashboard_layout.dart` and `alhambra/lib/layouts/digit_plugin_host.dart` — responsive application-shell layout plugin, not a freeform dashboard-widget editor.
- `alhambra/lib/plugins/dashboard/` — a separate metrics-dashboard plugin.
- `modules/commerce/dashboard/` — commerce capability dashboard/presentation models and screens.

None of these paths should be assumed to be a consumer of `ky_digit_builder` without import and runtime composition evidence. In particular, a responsive shell layout is not the same thing as user-editable dashboard composition.

### Restaurant

The Restaurant package exists at `modules/fnb/ky_restaurant/` and includes floor-related workspace models, floor-panel presentation, demo floor-zone data and reservation seating workflows. These are Restaurant-owned domain/presentation concerns. This audit does not establish that Restaurant currently consumes the generic layout editor.

The future Restaurant extension should own physical objects and validation (venue/floor/area/table/seat/wall/door/clearance/accessibility). It must reference stable Restaurant entity IDs from editor nodes rather than making editor-node IDs the operational identity.

## 4. Persistence and compatibility status

The repository tree and targeted source reads establish that the duplicated model set includes layout config, component data, responsive properties, templates, layout versions/history, collaboration state, and editor state. The adapter maps geometry and configuration between the local model and the unresolved shared package.

The following are **not yet inventoried or characterized**:

- All imports/exports and package consumers, including relative imports and generated sources.
- Route registrations, provider scopes and host composition.
- Persisted storage keys, database tables, preference keys and serialized JSON payloads.
- Real saved POS/Dashboard layouts and legacy schema variants.
- Template catalogs, import/export files, version-history payloads and collaboration/revision persistence.
- Unknown component kinds, malformed payload behavior and defaulting/migration semantics.
- Golden fixtures and round-trip behavior for every persisted layout format.

No migration or codec change is safe until these are captured. The M1 contract's versioned document envelope remains a proposal, not a replacement schema.

## 5. M2 extraction gate

Before extracting code, complete all of the following in a full repository checkout:

1. Generate a complete import/dependency graph for both source roots and identify every consumer.
2. Trace public exports, routes, providers, package manifests, generated code and host registration.
3. Locate the authoritative `ky_builder_shared` owner or formally retire the stale adapter with an explicit compatibility plan.
4. Inventory every persisted key and serialized payload, including templates, import/export and version history.
5. Capture golden fixtures from representative existing POS/editor layouts and any confirmed Dashboard editor payloads.
6. Add characterization tests for geometry parity, codec round trips, unknown kinds and legacy defaults.
7. Decide the canonical package boundary and compatibility facade only after the above evidence is reviewed.

After the gate is satisfied, the likely target remains:
- pure-Dart shared layout document/geometry core;
- optional Flutter editor UI;
- independent POS, Dashboard and Restaurant catalogs/renderers/inspectors;
- host-owned persistence, authorization, revisions and realtime transport.

Do not turn the current POS `ComponentType` catalog into a universal registry. Do not put Dashboard query/chart semantics or Restaurant physical constraints into the shared core.

## 6. Validation record

Evidence gathered from the repository's recursive Git tree and targeted file reads:

- Full 111-to-111 source-tree blob comparison: **passed; all files identical**.
- Package manifest/public barrel/test inspection: **confirmed template scaffolding**.
- Adapter import and unresolved dependency inspection: **confirmed unresolved in repository tree and package manifest**.
- POS, Dashboard, shell-layout and Restaurant adjacent-path inventory: **partial inventory only**.
- GitHub code search: **incomplete/no-result response; not accepted as proof of no consumers**.
- Local source dependency graph, full-checkout grep, Dart format/analyzer/tests, Flutter tests and runtime integration tests: **not run**.

This is a documentation-only audit. No source code, public API, persisted schema or runtime behavior changed.

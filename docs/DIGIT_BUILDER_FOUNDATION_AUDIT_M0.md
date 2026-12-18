# Layout builder foundation audit M0

**Status:** architecture audit; no source migration or deletion authorized.  
**Snapshot:** `main`, 2026-12-15.  
**Scope:** `modules/tools/digit_builder`, `modules/tools/ky_digit_builder`, dashboard layout composition, and the F&B Restaurant spatial-layout direction.

## Decision

Consolidate the genuinely shared layout foundation, not the domain-specific builders.

POS, Dashboard and Restaurant should be independent extensions over shared geometry/editor contracts. They must not share one global component enum, one renderer switch, or one domain model.

| Concern | Shared foundation | Extension ownership |
|---|---|---|
| Coordinates, bounds, transforms, sizing, constraints | Yes | Domain-specific policies may add validation |
| Grid/snap, alignment, selection, viewport, drag/resize | Yes | Optional editor contributions |
| Undo/redo and document revision mechanics | Generic mechanics only | Host/domain persistence and semantic commands |
| Responsive breakpoints and overrides | Shared primitives | Dashboard/POS presentation policy |
| Component identity and serialization envelope | Generic stable IDs/schema/versioning | Domain payload and migration |
| Catalog, palette, property schema, renderer | Extension contract only | POS, Dashboard, Restaurant |
| Data bindings and actions | Typed generic contracts where possible | Domain-owned query/command adapters |
| Physical floor semantics, table/seat identity, capacity, clearance | No | Restaurant |
| KPI/chart/widget meaning and data queries | No | Dashboard |
| Product/cart/payment semantics | No | POS |

The shared editor is a reusable tool. It is not the owner of POS, Dashboard, or Restaurant business concepts.

## Repository evidence

### 1. Two source trees contain duplicate content

The following sampled files have identical Git blob hashes in the current tree:

- `modules/tools/digit_builder/models/component.dart` and `modules/tools/ky_digit_builder/lib/digit_builder/models/component.dart`
- `modules/tools/digit_builder/models/digit_config.dart` and `modules/tools/ky_digit_builder/lib/digit_builder/models/digit_config.dart`
- `modules/tools/digit_builder/adapters/shared_builder_adapter.dart` and `modules/tools/ky_digit_builder/lib/digit_builder/adapters/shared_builder_adapter.dart`

This proves those sampled files are byte-identical; it does **not** prove every file or consumer is identical. Do not delete either tree based on this sample.

### 2. `ky_digit_builder` is not yet a complete package boundary

The current `modules/tools/ky_digit_builder/pubspec.yaml` still has the generated package description and version `0.0.1`, no runtime dependencies, and a broad Flutter lower bound. Its public `lib/ky_digit_builder.dart` exports only a sample `Calculator`; its README and test are still Flutter-template placeholders.

The actual builder implementation is nested under `lib/digit_builder/`, but it is not exposed through the package barrel. Therefore the directory's existence and pubspec do not establish a usable public package or a stable dashboard-builder API.

### 3. The apparent shared adapter is not yet a verified dependency boundary

Both source trees contain `adapters/shared_builder_adapter.dart`, which imports `package:ky_builder_shared/ky_builder_shared.dart`. No `ky_builder_shared` package or path appears in the current repository tree, and `ky_digit_builder/pubspec.yaml` does not declare that dependency.

This must be resolved by locating the intended external package/workspace or replacing the unresolved dependency with an explicitly owned contract. Do not silently add a guessed package or copy its types.

### 4. The current renderer is POS-specific

The current `ComponentType` catalog includes button grid, cart panel, numpad, function panel, custom button, text label, image holder and separator. The `ComponentRenderer` switches over those values and renders product/cart data through a Riverpod layout-data-binding provider.

That is a POS presentation catalog, not a neutral renderer. It must remain outside the shared geometry core. A dashboard or restaurant renderer should register its own catalog and renderer rather than adding more cases to this switch.

### 5. Useful generic mechanics already exist

The source includes reusable mechanics worth preserving and extracting carefully:

- Freeform, grid, tabular-column and auto-grid layout modes.
- Canvas dimensions, grid snapping, minimum component dimensions and sizing presets.
- Component geometry, constraints, anchor modes, visibility/locking and responsive overrides.
- Selection, multi-selection, clipboard, layers/z-order and viewport state.
- Layout versions/history, templates, import/export previews and diagnostics.
- Collaboration-related state and drag/resize/alignment/placement services.

These are candidates for a shared foundation, not proof that the existing implementation is already cleanly separated. Each candidate still needs import, persistence, API and consumer tracing.

## Recommended target architecture

Use a small dependency graph with explicit optional layers:

```text
                  Product / application host
                            |
          +-----------------+------------------+
          |                 |                  |
      POS extension    Dashboard extension  Restaurant extension
      catalog +        widgets +            physical-object
      renderer         responsive policy    catalog + renderer
          |                 |                  |
          +-----------------+------------------+
                            |
                  Layout editor contracts
                            |
                 Shared layout editor UI
                            |
                  Shared layout core
```

### A. Shared layout core — pure Dart where practical

Own only domain-neutral document and geometry concepts:

- Canvas/document dimensions and coordinate-space metadata.
- Position, size, bounds, transforms and (when needed) rotation.
- Constraints, anchors, snapping and geometry calculations.
- Stable editor-node IDs, ordering and generic visibility/lock state.
- Responsive geometry overrides without dashboard-specific breakpoints policy.
- Versioned, validated document envelope and migration hooks.
- Deterministic geometry/layout algorithms with no Flutter, Riverpod, POS, F&B or dashboard imports.

Keep the core independent of persistence engines, routing, service locators and application state.

### B. Shared layout editor UI — optional Flutter package

Own reusable editing interactions:

- Canvas/viewport, zoom/pan and minimap.
- Selection, multi-selection, drag, resize, rotate and alignment guides.
- Layers, keyboard commands, undo/redo presentation and inspector shell.
- Grid overlays, responsive preview shell and accessibility behavior.
- Extension slots for palettes, inspectors, toolbar commands and overlays.

The editor should consume descriptors and callbacks; it must not know product/cart/KPI/table semantics.

### C. Domain-specific extensions

- **POS:** retain the current POS component catalog and product/cart renderer as a POS extension. Keep checkout and payment commands in their owning capabilities.
- **Dashboard:** provide widget definitions, dashboard-specific composition rules, responsive section/grid behavior and host-bound data queries. Charts should consume the existing Tenun integration; the layout engine should not implement another chart renderer.
- **Restaurant:** provide venue/floor/area spatial objects, table and seat references, physical constraints, service zones and restaurant-specific rendering. Keep physical table/seat IDs separate from editor-node IDs so moving a visual node does not change operational identity.

Extensions register definitions through stable contracts. Unknown component kinds must be preserved as opaque/versioned data or surfaced as unsupported; they must not silently deserialize as a POS button.

## Ownership and dependency rules

- Shared core must not import POS, Dashboard, F&B, Restaurant, Riverpod or Flutter widgets.
- Shared editor UI may depend on shared core and extension contracts, never on a concrete domain catalog.
- Domain extensions depend inward on shared contracts; the host composes the chosen extensions.
- Dashboard and Restaurant remain optional. A POS-only product must not pull them in.
- Do not make the F&B Restaurant package depend on the POS catalog merely because both use the same editor.
- Keep data reads, commands, authorization, tenant scope and persistence in host/domain adapters.
- Editor component IDs identify document nodes; domain IDs identify products, metrics, tables, seats or facilities. Never conflate them.
- Persisted layout documents require explicit schema versions and compatibility tests before any file move or serialization change.

## Staged migration plan

| Milestone | Outcome | Safety gate |
|---|---|---|
| M0 — this audit | Ownership decision and source evidence | No code movement |
| M1 | Define neutral geometry/document and extension contracts | Contract tests; no consumer migration |
| M2 | Extract pure-Dart core from duplicated source | Golden serialization fixtures and geometry parity tests |
| M3 | Establish a supported editor package/barrel | Public API tests; compatibility facade retained |
| M4 | Adapt POS catalog/renderer to the extension contract | POS behavior and persisted layout compatibility |
| M5 | Adapt Dashboard builder and Tenun widget contributions | Responsive composition and host-data tests |
| M6 | Add Restaurant spatial catalog and renderer | Stable table/seat identity and physical-layout validation |
| M7 | Retire duplicate source paths | Full import/export/route/provider/persistence/consumer graph and migration window |

M1 should begin with contracts and characterization tests, not a bulk move. M7 is the first milestone where duplicate source retirement can even be considered.

## Open audit items

1. Identify every consumer of both source paths, including imports, exports, route registrations, provider scopes and tests.
2. Verify whether `ky_builder_shared` is intended to be an external dependency, an unpublished package, or a stale adapter.
3. Confirm the intended public API and actual dashboard-specific implementation of `ky_digit_builder`; the current inspected renderer is POS-specific.
4. Inventory serialized layout JSON, saved templates, persisted keys and import/export fixtures before changing model ownership.
5. Compare every paired file, not only the sampled identical blobs.
6. Run `python3 scripts/architecture/source_dependency_graph.py` and its unit tests from a full checkout before approving source deletion.

## Validation status

This M0 was based on the repository tree and targeted source/manifest reads. A full local checkout, source dependency graph, Dart analyzer and Flutter tests were not run in this audit. No claim of package buildability, consumer completeness or migration safety is made.

# Shared layout architecture and package ownership M3

**Status:** architecture decision and migration plan; no source extraction yet.
**Depends on:** M2 consumer/compatibility audit.
**Decision scope:** shared editor foundation for POS, Dashboard and Restaurant spatial layout.

## 1. Decision

The current layout-builder implementation must stop being maintained as two copied source trees. The target is one neutral foundation, an optional Flutter editor, and domain-owned extensions.

Proposed logical package IDs:
- alhambra_digit_core — pure-Dart document, geometry, constraints, namespaced node identity, extension metadata, validation primitives and versioned serialization contracts.
- alhambra_digit_editor — optional Flutter editor experience: canvas/viewport, selection, drag/resize, snapping, alignment, layers, keyboard commands, local undo and editor presentation.
- Domain extensions remain with their owning capabilities: POS under Commerce/POS; Dashboard under Dashboard; Restaurant spatial layout under F&B/Restaurant.

These are proposed package IDs, not packages created in this milestone. Final path/name and dependency declarations must be validated against workspace conventions during implementation.

The editor is optional. A host may consume and render layout documents without embedding the editor. A domain may use core contracts without taking a Flutter dependency.

## 2. Target repository shape

```text
modules/
  tools/
    digit_core/                 # pure Dart, no Flutter/Riverpod
      lib/
        digit_core.dart         # deliberate public API
        src/
          document/
          geometry/
          constraints/
          nodes/
          extensions/
          serialization/
          commands/
      test/
        geometry/
        serialization/
        compatibility/
    digit_editor/               # optional Flutter editor UI
      lib/
        digit_editor.dart
        src/
          canvas/
          viewport/
          selection/
          interactions/
          layers/
          history/
          inspector/
          extension_slots/
      test/
  commerce/
    point_of_sales/              # POS catalog, renderer, inspectors, bindings
  dashboard/                     # dashboard widgets, composition, Tenun adapters
  fnb/
    ky_restaurant/
      lib/src/spatial_layout/    # venue/floor/area/table/seat semantics
```

This is an ownership map, not an instruction to create every directory immediately. Do not introduce empty packages or placeholder barrels merely to match the diagram.

## 3. Dependency rules

```text
POS extension ───────────┐
Dashboard extension ────┼──> digit_core
Restaurant extension ───┘

digit_editor ─────────────> digit_core

Application host ──────────> selected extensions + editor (optional)
Application host ──────────> persistence/auth/revision adapters
```

- digit_core must not import Flutter, Riverpod, UI packages, POS, Dashboard, F&B, Restaurant or application hosts.
- digit_editor may import Flutter and digit_core, but not concrete domain catalogs, repositories or global providers.
- Domain extensions own component kind catalogs, property schemas, defaults, renderers, inspectors, data bindings and domain validation.
- Persistence, tenant authorization, revision concurrency, collaboration transport and audit remain host/domain responsibilities.
- Tenun is integrated by the Dashboard extension through existing chart adapters; the shared editor must not own a chart engine.
- Restaurant physical validation belongs to Restaurant services, not generic geometry.

## 4. Existing-source classification

The current duplicated source should be split by responsibility, not copied into a third tree.

| Existing source | Target ownership | Notes |
|---|---|---|
| models/digit_config.dart | Core + editor configuration split | Logical canvas/geometry constraints in core; grid visibility and editor preferences in editor. |
| Geometry fields in models/component.dart | Core | Replace Flutter Offset, Size and Rect with platform-neutral scalar value objects. |
| ComponentStyle and Flutter style fields | Editor/domain presentation | Color, Border, EdgeInsets, shadows and BorderRadius are not core geometry. |
| ComponentType enum | POS extension initially | Current values include button grid, cart panel and numpad; never promote this POS catalog into a universal enum. |
| ComponentRenderer | POS extension initially | Current renderer directly reads Riverpod and product/cart bindings; replace with injected immutable view data and callbacks. |
| LayoutState document/codec | Core contract + compatibility codec | Separate persisted document from transient selection, viewport and editor state. |
| LayoutStateNotifier | Editor application services | The current provider file is approximately 4,798 lines; split commands/actions by responsibility before growing it further. |
| Canvas, viewport, selection, alignment and layer widgets | Editor | Keep UI-only state out of persisted domain documents. |
| shared_builder_adapter.dart | Remove only after ownership resolution | Its ky_builder_shared dependency is unresolved; do not guess a replacement dependency. |
| POS-specific property editors and data binding | POS extension | Product/cart semantics must not leak into shared editor. |

## 5. Document and identity boundaries

The persisted layout document represents design-time composition. It is not a live operational state store.

- Document ID identifies a saved layout.
- Node ID identifies an editor node within a document.
- Kind key is a namespaced extension-owned identifier, e.g. pos.product-grid, dashboard.metric-card or restaurant.table.
- Domain entity ID identifies the actual business object, e.g. a physical restaurant table or POS action.
- Runtime session ID identifies an editor/preview session.

Moving or resizing a node changes geometry only. Duplicating a visual node must not duplicate the business entity. Restaurant table/seat identities remain stable when floor layouts are rearranged.

Persist only stable design-time data. Selection, hover, viewport pan/zoom, drag previews, active inspector tab and temporary guides belong to editor session state unless a specific host preference is intentionally persisted separately.

## 6. Compatibility strategy

No source move or deletion is included in M3. The implementation sequence is:

1. Create characterization fixtures from existing layout JSON and templates.
2. Define neutral core value objects and codec tests without changing the old serializer.
3. Implement a compatibility codec that reads the current format and writes either the legacy format or a versioned new envelope under explicit opt-in.
4. Preserve unknown namespaced node kinds and opaque extension properties through load/save.
5. Extract geometry/document types into digit_core.
6. Extract editor widgets and interactions into digit_editor.
7. Migrate POS renderer/catalog/bindings into Commerce/POS.
8. Add Dashboard extension only when an actual editable-dashboard consumer is confirmed.
9. Add Restaurant spatial extension against Restaurant-owned physical entities.
10. Deprecate old paths only after all imports, persisted data and consumers are migrated and verified.

Never silently coerce an unknown kind to the first POS enum value or map an unsupported layout mechanism to another mechanism. Return a typed unsupported/unknown representation or preserve the original payload.

## 7. Package and API quality gates

- Accurate package manifests and supported Dart/Flutter constraints.
- Deliberate public barrel; no generated Calculator scaffold.
- No undeclared or unresolved imports.
- No global provider dependency in reusable editor components.
- Stable extension registration scoped to an editor/host instance.
- Duplicate extension and kind registration rejected deterministically.
- Geometry validation rejects NaN/infinite dimensions and invalid negative sizes.
- Versioned codec tests cover old/new formats, unknown kinds and unknown fields.
- Golden fixtures cover representative POS layouts and every confirmed editor consumer.
- Analyzer, formatter, unit tests and Flutter widget tests run in the actual package/workspace.

## 8. M3 validation

Reviewed source confirms:

- The duplicated ComponentData model imports Flutter and persists Flutter presentation style alongside geometry.
- ComponentType is a closed enum with POS-specific values including button grid, cart panel and numpad.
- ComponentRenderer imports Flutter and Riverpod and directly reads product/cart bindings.
- LayoutState combines serialized document data with editor/runtime state.
- digit_state_provider.dart is approximately 4,798 lines and needs responsibility-based decomposition.
- ky_digit_builder still has a generated Calculator public barrel/test and an unresolved shared adapter dependency.

No package was created, no source was moved/deleted, and no public API or persisted format changed. Local Dart/Flutter checks were not run. M3 establishes target ownership and migration order; M4 should begin with characterization fixtures and pure-Dart geometry/document extraction.
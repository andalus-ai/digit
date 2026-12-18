# Shared layout contracts M1

**Status:** proposed contracts for review; not yet implemented as a public package API.  
**Depends on:** [M0 foundation audit](LAYOUT_BUILDER_FOUNDATION_AUDIT_M0.md).  
**Scope:** domain-neutral layout document, geometry, extension registration and editor commands.

## 1. Contract decision

M1 defines the seam before moving source. The current `ComponentData` is not the shared contract: it mixes Flutter geometry/style types, POS `ComponentType`, POS defaults, and serialized component properties.

The target contract separates four things:

1. **Layout document** — versioned persisted arrangement.
2. **Layout node** — editor identity plus generic geometry and namespaced component kind.
3. **Extension definition** — domain-owned component schema, defaults, validation and renderer.
4. **Editor command** — generic geometry/document editing intent.

The contract is not a business-domain model and does not dictate storage, routing, state management or host authorization.

## 2. Proposed dependency layers

```text
POS / Dashboard / Restaurant extension packages
  - component definitions and property schemas
  - domain-specific renderers and inspectors
  - domain adapters for reads/commands
                    |
          Layout extension contracts
                    |
          Shared layout editor UI (Flutter)
                    |
          Shared layout core (pure Dart)
                    |
       Host persistence / routing / auth
       (injected; never owned by the editor)
```

Dependency direction is inward. The shared core knows no extension package. The editor UI knows extension contracts, but not POS, Dashboard, F&B or Restaurant implementations. The host composes only the extensions it ships.

## 3. Document envelope

The canonical document envelope should be explicit and versioned:

| Field | Meaning |
|---|---|
| `schemaVersion` | Integer schema version for migrations |
| `documentId` | Stable layout document identity |
| `revision` | Monotonic host/domain revision, not a client timestamp |
| `extensionId` | Owning extension namespace for the document |
| `canvas` | Logical coordinate-space dimensions and unit |
| `nodes` | Ordered list of generic layout nodes |
| `breakpoints` | Optional named responsive profiles/constraints |
| `metadata` | Bounded, non-secret extension metadata |

A document must be validated before use. Unsupported future schema versions must be preserved or rejected explicitly; they must never be silently rewritten as the current version.

The host owns optimistic concurrency and durable revision assignment. The editor may produce a proposed document update, but it cannot claim a save succeeded until the host confirms it.

## 4. Generic layout node

Proposed conceptual shape (not yet a Dart API):

```dart
class DigitNode {
  final String id;                 // stable editor-node identity
  final String kind;               // namespaced: "pos.product_grid"
  final int kindVersion;           // extension payload schema version
  final LayoutGeometry geometry;
  final LayoutConstraints constraints;
  final Map<String, Object?> properties;
  final Map<String, ResponsiveGeometry> responsive;
  final bool isLocked;
  final bool isVisible;
  final int zIndex;
  final Map<String, Object?> metadata;
}

class DigitGeometry {
  final double x;
  final double y;
  final double width;
  final double height;
  final double rotationRadians;
}
```

Rules:

- Geometry uses finite logical canvas units with a documented origin and axis direction. It must not depend on device pixels, Flutter `Offset`, `Size`, `Rect` or `Matrix4`.
- Width and height must be positive and satisfy explicit minimum/maximum constraints.
- Rotation is a generic transform value; domain-specific rotation restrictions belong to extension validation.
- Node IDs are stable across move, resize, reorder and document save. Duplicating a node creates a new ID.
- `kind` is a stable, namespaced string, not a shared enum. Examples: `pos.cart_panel`, `dashboard.metric_card`, `restaurant.dining_table`.
- `properties` are extension-owned JSON-compatible values validated by that extension's versioned schema.
- `metadata` is for bounded editor metadata only. It is not a secret store or an untyped business database.
- A node may include an optional typed domain reference in the extension payload. That reference is distinct from the editor node ID.
- Unknown kinds and newer kind versions must remain round-trippable as opaque payloads where possible. The editor must show an unsupported placeholder rather than coercing them to a POS default.

The exact encoding and value types must be finalized with characterization fixtures before implementation.

## 5. Geometry and constraints

The shared core should provide deterministic pure functions for:

- Translate, resize, rotate and normalize bounds.
- Snap-to-grid and alignment calculations.
- Apply minimum/maximum size and aspect-ratio constraints.
- Resolve anchor behavior against a changed canvas size.
- Compute selection bounds and collision/containment primitives.
- Resolve responsive geometry from an explicitly selected profile.

The core must not impose one layout policy on all consumers. Freeform, grid, auto-grid and tabular/section composition are policies or algorithms selected by a document/extension, not assumptions embedded in every node.

Keep physical-space validation out of generic geometry. Restaurant extensions add aisle clearance, wall/door collision, table capacity and accessible-route rules. Dashboard extensions add widget span, breakpoint and section-flow rules. POS extensions add terminal-specific control sizing and interaction constraints.

## 6. Extension contracts

An extension contributes a set of definitions under its own namespace. Conceptually:

```dart
abstract interface class DigitExtension {
  String get extensionId;
  int get apiVersion;
  Iterable<LayoutComponentDefinition> get components;
}

abstract interface class DigitComponentDefinition {
  String get kind;
  int get kindVersion;
  Object? createDefaultProperties();
  LayoutValidationResult validateProperties(Object? properties);
  LayoutValidationResult validatePlacement(
    LayoutNode node,
    LayoutDocument document,
  );
  // Renderer/inspector are supplied by the Flutter extension layer,
  // not by the pure-Dart core.
}
```

The final API may use immutable DTOs and callbacks instead of these illustrative interfaces. It must not expose Flutter widget types from the pure-Dart core.

Extension registration requirements:

- Reject duplicate `extensionId` and duplicate `kind` registrations deterministically.
- Validate supported API and kind versions.
- Keep registration scoped to the host/editor instance; no global mutable registry.
- Isolate extension failure so one invalid catalog does not corrupt another.
- Preserve unknown serialized nodes even when their renderer is unavailable.
- A definition may expose palette metadata, inspector schema, placement validation and renderer through separate optional Flutter contributions.

## 7. Renderer and inspector separation

The shared editor UI should render a node by resolving its namespaced kind against the active extension registry. It must not contain a `switch(ComponentType)` for all product domains.

A renderer receives an immutable node/view model and a narrow host-provided context. It must not access global providers, persistence entities, router state, authentication state or network clients directly.

The inspector is likewise extension-owned. Generic geometry controls can be shared, while domain properties are rendered by the extension.

## 8. Command and history contracts

Generic editor commands cover document mechanics only:

- Add/remove node.
- Move/resize/rotate node.
- Change z-order.
- Lock/unlock and show/hide.
- Duplicate node with a new editor ID.
- Group/ungroup where the document model supports grouping.
- Apply responsive geometry.
- Undo/redo an editor-local command.

Commands must be deterministic and validate preconditions. The shared editor's undo/redo history is not a durable audit log. Semantic operations such as assigning a restaurant table, changing a KPI query or changing a POS action are extension/host commands and may require authorization or persistence.

Collaboration and concurrent editing require a separate revision/conflict protocol. A local command stack does not imply distributed merge safety.

## 9. Identity boundaries

| Identity | Owner | Example |
|---|---|---|
| Layout document ID | Host/domain | Floor plan or dashboard layout |
| Layout node ID | Layout document | The visual node selected on canvas |
| Extension kind | Extension | `restaurant.dining_table` |
| Domain entity ID | Domain capability | Canonical restaurant table ID |
| Runtime session ID | Domain capability | Seating/service session |

Moving a restaurant table's visual node must not change the table ID, active reservation, seating session or order association. Likewise, moving a dashboard metric card must not change the underlying metric definition.

## 10. Domain extension ownership

### POS extension

Owns button grids, cart panels, numpads, function panels, product grids, terminal-specific actions and their property schemas. Product, cart, checkout and payment semantics remain with their owning capabilities.

### Dashboard extension

Owns metric cards, charts, tables, filters, text/summary panels, widget query configuration, responsive dashboard composition and dashboard-specific layout rules. Chart rendering consumes the existing Tenun packages; the shared layout engine does not become a charting library.

### Restaurant extension

Owns venue/floor/area composition, tables, seats, booths, walls, doors, windows, service stations, physical dimensions and spatial validation. Table/seat identities and reservation/occupancy semantics remain in Restaurant/Reservation domain models, not in the generic layout document.

## 11. Serialization and compatibility requirements

Before extracting code, capture golden fixtures from current POS and Dashboard layout payloads, including:

- Legacy component type keys and default behavior.
- Missing/nullable fields and old schema variants.
- Responsive overrides, constraints, ordering and canvas sizing.
- Templates, import/export and version history payloads.
- Unknown component keys and malformed values.
- Round-trip behavior for every currently persisted layout shape.

Migrations must be explicit and one-way per schema version, deterministic, idempotent where practical, and tested against real fixtures. Do not silently map unknown component kinds to `customButton` or another default.

Keep compatibility facades for existing imports until every consumer and persisted-data path has migrated.

## 12. Acceptance criteria for M1

- [ ] Shared core contract has no Flutter, Riverpod, POS, Dashboard or Restaurant imports.
- [ ] Geometry and document DTOs are immutable and deterministic.
- [ ] Component kinds are namespaced strings, not a global enum.
- [ ] Extension registration is instance-scoped and rejects duplicate IDs/kinds.
- [ ] Unknown component payloads round-trip without lossy coercion.
- [ ] Editor-node identity is separate from domain entity identity.
- [ ] Renderer and inspector contracts live in the Flutter extension layer.
- [ ] Host owns persistence, authorization, concurrency and revision confirmation.
- [ ] Golden fixtures characterize existing persisted POS/Dashboard layouts.
- [ ] Existing public imports remain source-compatible during staged migration.

## 13. Deferred decisions

The following are intentionally not decided by M1:

- Whether the canonical pure-Dart package should be a new `ky_digit_core` package or a subpackage of an existing neutral foundation.
- Whether the shared Flutter editor should be a separate package or an optional layer of `ky_digit_builder`.
- Which current source tree becomes the compatibility facade and which becomes the implementation owner.
- Exact responsive breakpoint vocabulary.
- Collaboration merge semantics and durable history.
- 2D/3D scene graph or rendering technology.

These decisions require the full consumer graph, package workspace constraints and persisted-layout fixtures. Do not create another `ky_builder_shared` package or add guessed dependencies to resolve the current adapter import.

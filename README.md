# Digit

**Digit is a multi-purpose digital-twin layout and spatial-operations platform.**

Digit provides a reusable foundation for describing, editing, visualizing, validating, and operating spatial environments. A restaurant, factory, parking facility, warehouse, campus, or other physical environment should reuse the same spatial foundation and add only the domain-specific assets, rules, behaviors, and integrations it needs.

## Product direction

- **One spatial foundation:** geometry, coordinate systems, layout documents, stable identities, assets, layers, editing, import/export, collaboration, and visualization.
- **Composable domain extensions:** restaurant, factory, parking, warehouse, retail, campus, and future domains contribute their own asset catalogs, semantics, constraints, and operational adapters.
- **Design-time and runtime separation:** authored layouts are not live operational truth. Runtime systems provide occupancy, reservations, machine state, inventory, telemetry, and other time-varying projections.
- **2D first, 3D capable:** 2D editing and rendering remain useful independently; 3D is an optional visualization and interaction capability.
- **Mobile first:** workflows must work on mobile before being expanded for tablet, desktop, and web.
- **Provider-neutral core:** storage, identity, tenancy, authorization, realtime transport, telemetry ingestion, and durable transactions belong to host integrations.

## Architecture at a glance

| Layer | Responsibility |
|---|---|
| Spatial core | Geometry, coordinates, documents, stable identities, constraints, serialization |
| Asset system | Versioned reusable assets, media references, packages, processing contracts |
| Editor | 2D canvas, selection, transforms, layers, history, inspectors, accessibility |
| Visualization | 2D renderers, optional 3D scene adapters, overlays |
| Collaboration | Presence, leases, fencing, conflict and publication contracts |
| Domain extensions | Restaurant, factory, parking, warehouse, and future domain semantics |
| Runtime adapters | Live telemetry, occupancy, reservations, equipment state, event projections |
| Host applications | Auth, tenancy, permissions, persistence, transport, transactions, audit |

## Domain extension principle

A domain extension may define asset kinds, metadata schemas, validation rules, inspectors, renderers, runtime bindings, and workflows. It must not fork the spatial engine or redefine generic geometry, selection, transforms, persistence, asset versioning, or collaboration.

Examples:

- Restaurant: venue, floor, dining area, table, seat, kitchen station, service zone.
- Factory: site, building, production line, machine, workstation, safety zone, utility route.
- Parking: facility, level, parking bay, accessible bay, entry/exit, charging point, guidance zone.

These are domain concepts, not a mandate to place all domain logic in the core.

## Project status

The repository is being established as the canonical home for Digit. The previous layout-builder work in Alhambra is the implementation source to be audited and carried forward—not copied blindly. See the [architecture](docs/architecture/README.md), [roadmap](docs/ROADMAP.md), and [AGENTS.md](AGENTS.md).

## Development principles

- Prefer existing capabilities and shared contracts over duplicate implementations.
- Keep core packages pure and small; make Flutter UI and domain extensions optional.
- Preserve stable IDs when visual nodes move; keep editor-node IDs distinct from domain-entity IDs.
- Keep ephemeral editor state and live runtime state out of canonical layout documents.
- Require explicit migrations for persisted schema changes.
- Never treat presence or client-side state as authoritative permissions or operational truth.
- Add characterization tests and trace consumers before moving or deleting legacy code.
- Record test execution honestly; authored tests are not equivalent to passing tests.

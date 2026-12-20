# Digit Architecture

## 1. Product definition

Digit is a multi-purpose digital-twin platform for spatial environments. It models the authored physical structure of a place, provides tools to edit and visualize that structure, and connects it to domain systems that supply live operational state.

The first domain is restaurant. Future domains include factory, parking, warehouse, retail, campus, and other environments. They should reuse the same spatial engine.

## 2. Core mental model

Digit separates four concerns:

1. **Spatial definition:** where things are, their shape, dimensions, hierarchy, coordinate frame, and stable identity.
2. **Domain semantics:** what an object means in a particular industry and which rules apply.
3. **Operational state:** what is happening now, such as a table being occupied, a machine running, or a parking bay being available.
4. **Presentation:** how the same spatial meaning is rendered in 2D, 3D, mobile, desktop, web, or monitoring screens.

Do not collapse these concerns into one universal object model.

## 3. Target package boundaries

Names are logical targets; inspect and reconcile carried-forward source before creating duplicate packages.

- digit_spatial_core: pure spatial primitives, coordinate frames, stable IDs, document model, constraints, schema and migration contracts.
- digit_assets: reusable, versioned asset definitions and references, manifests, packages, import/export and lifecycle contracts.
- digit_editor_core: pure interaction state, selection, snapping, transforms, undo/redo and gesture transactions.
- digit_editor_flutter: optional Flutter canvas, mobile-first interaction, inspectors, layers, accessibility and renderer extension points.
- digit_visualization_2d: optional 2D renderers and overlays.
- digit_visualization_3d: optional 3D scene adapter, camera, picking and visualization; never required by spatial core.
- digit_collaboration: provider-neutral presence, leases, fencing, conflict and publication contracts/runtime session.
- digit_domain_restaurant: restaurant assets, spatial semantics, validation, inspectors, workflows and runtime bindings.
- digit_domain_factory: factory assets and production/equipment semantics.
- digit_domain_parking: parking assets, availability semantics and guidance integrations.
- digit_runtime: provider-neutral contracts for snapshots, telemetry references, event projections and time-series state where justified.

These are target boundaries, not an instruction to create all packages immediately. Keep packages optional and avoid premature abstraction. The D1 inventory maps the actual Alhambra package set to these candidate boundaries; preserve existing package IDs during the first transfer and reconcile overlapping packages before creating a Digit-named package.

## 4. Extension model

Each domain registers namespaced asset kinds and contributes:
- Versioned metadata schema and migration.
- Asset palette/catalog and reusable templates.
- Renderer and inspector extensions.
- Domain-specific spatial constraints and validation.
- Mapping from editor node ID to domain entity ID.
- Runtime binding definitions and domain-owned operational projections.
- Domain workflows and adapters.

A shared spatial node should remain meaningful without loading every domain extension. Unknown kinds must be preserved safely and rendered with a fallback.

## 5. Design-time versus runtime

Canonical layout documents contain authored structure and stable references. They do not contain transient cursor positions, collaborator presence, selection, viewport, undo history, telemetry streams, reservation status, machine status, or live occupancy.

Runtime state is delivered as versioned, timestamped projections keyed by stable domain entity IDs. Hosts/domain services define freshness, ordering, conflict resolution, authorization, and retention. A stale or disconnected view must be visibly distinguishable from current state.

## 6. Spatial model

Use explicit coordinate-frame metadata and units. Define a stable world/local coordinate convention before adding cross-floor, multi-building, site, or 3D workflows. Geometry must validate finite values and valid dimensions. Avoid silently interpreting units or coordinate systems.

2D remains a first-class authoring surface. 3D should consume shared spatial semantics through an adapter and must not force 3D dependencies into core or domain packages.

## 7. Assets and media

Separate reusable versioned definitions from placed instances. Asset IDs, asset version IDs, editor node IDs, and domain entity IDs are distinct. Media bytes live in host storage; core holds provider-neutral references and metadata only. Import must stage, validate, resolve references, and commit atomically through the host.

## 8. Collaboration and publication

Presence is ephemeral and advisory. Edit leases are concurrency controls, not authorization. Use fencing tokens and optimistic revisions; validate them atomically in the durable publication transaction. Never silently overwrite a newer document or asset version. Conflicts require an explicit user-visible resolution path.

## 9. Host responsibilities

Host applications own identity, tenant/workspace authorization, storage, transport, trusted server time, telemetry ingestion, durable transactions, audit, retention, malware scanning, signed URLs, and operational source-of-truth services.

## 10. Migration from Alhambra

The previous implementation is a source of proven capabilities and compatibility contracts. Carry it forward incrementally:
- Audit the new repository and source tree before copying.
- Inventory packages, tests, docs, dependencies, consumers and public APIs.
- Preserve schema IDs and compatibility where possible.
- Rename packages only with an explicit migration/deprecation strategy.
- Keep provenance links to source PRs and milestone docs.
- Do not bulk-copy the duplicated legacy layout-builder trees.
- Do not claim a migration is complete until source and target tests and consumer integration are verified.

The first source baseline is documented in [D1 — source and migration inventory](../migration/source-inventory-d1.md). D1 identifies package and manifest risks, but does not establish a passing build or complete consumer graph. Treat its unresolved gates as prerequisites to source extraction.

## 11. Quality attributes

Correctness, data integrity, tenant isolation, accessibility, responsive behavior, deterministic serialization, safe unknown-kind handling, performance on mobile hardware, and observable runtime freshness take precedence over adding visual effects.


## 12. Multi-perspective visualization

Digit presents one spatial document through 2D plan, 3D scene and isometric/axonometric views. These are coordinated projections, not separate documents or editor engines. The renderer-neutral view contract and delivery gates are specified in [Multi-Perspective Visualization](multi-perspective-visualization.md).

The canonical world convention defaults to right-handed X/Y horizontal and Z-up, with explicit coordinate-frame units and local/world transform semantics. Existing Studio metre-to-Core 1:1 behavior remains a compatibility policy until an explicit migration changes it. Camera, projection, viewport, selection and transient renderer state remain outside canonical layout serialization.

2D stays independently consumable. 3D is an optional visualization adapter over shared geometry and versioned asset references. Isometric is a predictable orthographic axonometric projection. All perspectives share stable node IDs, document revision, validation and history. Volumetric editing is gated on explicit shared-model geometry semantics; renderer-local depth is never canonical data.

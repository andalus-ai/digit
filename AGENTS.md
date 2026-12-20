# Digit Agent Instructions

## Product direction

Digit is a domain-neutral digital-twin spatial platform. Restaurant is the first Studio use case, not the product boundary. Future domain packs may describe factories, parking facilities, warehouses, campuses, retail spaces, transport hubs and other physical environments.

## Non-negotiable architecture rules

1. **Domain-neutral spatial core.** Geometry, transforms, document identity, coordinate math, generic editor interaction and portable asset references belong in shared packages.
2. **Design-time versus runtime.** Layout documents describe authored spatial intent. Reservations, occupancy, machine state, parking sessions, telemetry, inventory and alerts are runtime projections owned by domain/host systems.
3. **Stable identities.** Editor node IDs are distinct from domain entity IDs and asset IDs. Moving/resizing a node must not change its domain identity.
4. **Provider-neutral boundaries.** Core packages must not depend on a specific database, realtime vendor, cloud storage, auth provider, tenant implementation, or telemetry platform.
5. **Optional capabilities.** 3D, collaboration, asset processing, specialized renderers, and domain packs must be optional and independently consumable.
6. **Mobile first.** Design interaction contracts and UI for constrained mobile screens first; ensure tablet, desktop, and web remain supported.
7. **2D and 3D separation.** Keep 2D geometry/document semantics independent of 3D scene/rendering packages. 3D is an optional adapter over shared spatial meaning.
8. **No duplicate engines.** Before adding a package or abstraction, inspect existing Digit and carried-forward Alhambra capabilities. Extend or consolidate instead of cloning.
9. **Safe migration.** Do not move/delete legacy source trees until consumers, routes, providers, manifests, persistence keys, serialized fixtures, and characterization tests are traced.
10. **Tenant and security boundaries.** Hosts enforce authorization, tenant/workspace scope, server time, audit, durable transactions, and asset access. Client presence/leases are not authorization by themselves.
11. **Preserve source provenance.** Every transferred package records its exact source repository/ref/commit, source paths, package manifest, public exports, and source test inventory. Do not infer provenance from milestone summaries alone.
12. **No namespace churn during extraction.** First transfer a package boundary with its existing package ID and schema identifiers. Package renames, import rewrites and deprecations require a separate compatibility plan and focused PR.
13. **Verify the graph, not just manifests.** Inspect package imports, barrels, consumers, routes, provider scopes, generated files and runtime composition. A pubspec dependency graph alone is insufficient.
14. **Characterize persisted behavior.** Capture real legacy payloads, storage keys, unknown fields and round-trip fixtures before changing codecs or canonical schemas.
15. **Studio is a host composition, not a second spatial core.** Its current `LayoutSchema`/`LayoutElement` and canvas are legacy application contracts. Add a lossless adapter to `alhambra_digit_core` and migrate interaction to `alhambra_digit_editor`; do not silently fork or delete the current JSON contract.
16. **One canonical editor engine.** Treat `digit_editor` as the full-featured shared editor candidate. Audit consumers of `digit_editor_flutter` and either make it a thin compatibility facade or deprecate it; do not extend both independently.
17. **Canonical model names with compatibility aliases.** New Core APIs use `Digit*` declarations and matching constructor names. Preserve existing `Layout*` consumer symbols through explicit typedef aliases until a separately planned deprecation. Never declare a class with a constructor named after a different type.
18. **Studio adapter sidecars are explicit.** Preserve Studio-only metadata (domain preset, canvas/grid settings, hierarchy, operational status and unknown JSON fields) outside the generic Core document. Never encode operational status as canonical design-time node properties. Carry the adapter sidecar with the Core snapshot when round-tripping the legacy Studio JSON contract; do not claim `CanonicalLayoutCodec` alone can reproduce that legacy payload. The host owns trusted update timestamps and persistence.
19. **One canvas, one gesture router.** During Studio migration, `digit_editor` owns pointer routing, selection gestures, pan/zoom, snapping, arrange, resize and generic transform interaction. Studio may provide domain renderers and extension gesture capture through the shared canvas API, but must not layer a second competing canvas or nested gesture arena over it.
20. **One edit transaction path.** Map each completed shared-editor document update to exactly one Studio persistence/history transaction. Do not record transient pointer previews as undo entries; do not duplicate undo stacks for the same geometry operation. Validate document identity/revision and selected stable IDs before applying a commit.
21. **Keep host-owned state outside the shared document.** Studio retains domain status, generator configuration, palette/inspector state, operation overlays, repository/persistence, and authorization. Runtime status changes must not enter design-time undo history. The adapter sidecar must travel with every document replacement and save/load operation.
22. **Responsive composition, shared interaction.** Use compact bottom sheets/drawers or focused full-screen panels on mobile; persistent palette/inspector panes on wide layouts. Responsive composition must not fork canvas behavior or alter serialized geometry. Preserve touch targets, keyboard access, and semantic labels.
23. **Unit policy is explicit.** Studio's current geometry is in metres; Core uses logical units. The existing adapter's 1:1 mapping is a documented compatibility policy, not a universal conversion. Any future host with different units must provide explicit conversion at its boundary.
24. **Domain renderer adapters stay outside shared editor packages.** Studio/domain packs translate their own asset definitions into `LayoutComponentRegistry` entries. `digit_editor` receives only generic Core nodes and renderer callbacks; it must not import Studio presets, statuses, or domain catalogs.
25. **Renderers are design-time only.** Do not paint live occupancy, reservation, machine health, or other operational status from the canonical node renderer. Compose those as host-owned overlays/projections with explicit freshness and source semantics.

## Domain extension contract

A domain extension may own:
- Namespaced asset-kind identifiers and versioned metadata schemas.
- Domain-specific inspectors, palettes, renderers, constraints, and validation.
- Mapping between stable spatial nodes and domain entities.
- Runtime bindings and projections for domain-owned operational state.
- Domain workflows and integration adapters.

A domain extension must not own or fork generic geometry, coordinate transforms, document serialization, generic editor gestures, asset versioning, or collaboration primitives.

## Implementation workflow

- Work in one reviewable milestone/PR at a time.
- Inspect current repository state and relevant prior implementation before editing.
- Prefer small, cohesive changes with tests and documentation.
- Add fixtures and compatibility tests before changing persisted formats.
- Run formatter, dependency resolution, analyzer, and focused tests when a supported checkout is available.
- Clearly distinguish authored tests from tests actually executed.
- Update package README, architecture docs, roadmap, and these instructions when ownership or contracts change.
- Avoid giant README/AGENTS documents; put detailed capability guidance beside its package and link it here.
- Use [the D1 source inventory](docs/migration/source-inventory-d1.md) as the initial migration baseline; update it when source evidence changes.

## Naming

Use **Digit** for the product/repository. Use “layout” only for the authored spatial-layout capability, not as the product-wide name. Avoid restaurant-specific names in shared packages.

26. **Paired Studio session owns document history, not UI selection.** `DigitStudioEditorSession` keeps `DigitDocumentHistory` and the `DigitStudioDocument` sidecar aligned across commit/undo/redo. It rejects stale base revisions and document identity changes. Do not mirror selection/viewport state in this session.

27. **History ownership is an explicit editor policy.** `DigitEditorHistoryMode.selfManaged` preserves standalone editor behavior. `DigitEditorHistoryMode.hostControlled` disables private undo/redo state and controls, emits one immutable document update per completed operation, and leaves history/keyboard undo routing to the host. Never record pointer previews as commits.

27. **Preserve public compatibility across package renames.** When migrating a public type from `Layout*` to `Digit*`, keep constructor names aligned with their declaring classes, add explicit typedef aliases for old type names, and retain compatibility export files for old public import paths when consumers may still use them. Verify the whole package graph with dependent-package tests; a package-local analyzer pass does not prove downstream compilation.

29. **Studio shared-editor composition stays in Studio presentation.** Compose `DigitStudioEditorSession`, `DomainPreset` renderers and `LayoutEditorCanvas` in a Studio-owned adapter. Do not add Studio catalogs, status, sidecars or session dependencies to `digit_editor`. The adapter must use host-managed history, commit each completed document operation with the revision captured by the rendered session, and notify the host after commit/undo/redo. Keep selection controlled by the embedding host; keep live status overlays outside the design-time renderer.
28. **Preserve public compatibility across package renames.** When migrating a public type from `Layout*` to `Digit*`, keep constructor names aligned with their declaring classes, add explicit typedef aliases for old type names, and retain compatibility export files for old public import paths when consumers may still use them. Verify the whole package graph with dependent-package tests; a package-local analyzer pass does not prove downstream compilation.

29. **Do not switch Studio canvases independently of command ownership.** The current `StudioController`/`LayoutCanvas` path owns `LayoutSchema` mutations and a legacy undo stack; `DigitStudioEditorSession`/`LayoutEditorCanvas` owns Core document history in the new path. Migrate them in coordinated slices so every user edit has exactly one authoritative document and history transaction. Never leave palette, inspector, generators, save/load or toolbar undo/redo writing to a second model after the shared canvas is mounted.

30. **Persist the paired Studio document, not only the Core projection.** When migrating persistence, save/restore the complete `DigitStudioDocument.toStudioJson()` payload (or an equivalent versioned envelope) so domain type, canvas/grid settings, hierarchy, operational status and unknown extension fields survive. Keep runtime status out of Core design-time undo; preserve schema-only repository compatibility until all consumers are migrated.

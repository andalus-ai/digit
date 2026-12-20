# Multi-Perspective Visualization: 2D, 3D and Isometric

## Status

Architecture contract and implementation plan. This document does not claim that a production 3D renderer or 3D editing workflow is already implemented.

## Goal

Let a user inspect and work with one Digit spatial document through three coordinated perspectives:

- **2D plan:** orthographic top-down authoring for precise placement, dimensions, layers and annotations.
- **3D scene:** perspective or orthographic 3D visualization for height, volume, vertical relationships, materials and spatial inspection.
- **Isometric:** a deterministic axonometric projection, normally orthographic, for readable 2.5D overviews of floors, equipment and spatial relationships.

These are view/projection modes over one spatial model, not separate document types, editors, or copies of placed objects.

## Non-negotiable invariants

1. One canonical spatial document, stable node IDs, asset references, domain-entity mappings and revision/history path.
2. Camera, projection, viewport, selection, gizmos, clipping and transient render state are presentation/session state; they are not serialized into the canonical authored layout unless a separately versioned saved-view feature is introduced.
3. A perspective switch never changes object identity, geometry, hierarchy, domain properties or operational state.
4. 2D remains independently useful and must not depend on a 3D package, renderer, GPU feature or 3D asset.
5. 3D is an optional adapter/capability over shared spatial semantics. Keep renderer-specific types out of spatial core and editor-core public contracts.
6. Design-time geometry and live operational overlays remain separate. Runtime overlays must retain source, timestamp/freshness and domain ownership.
7. Preserve unknown extension data and existing Studio sidecars through every view and edit operation.
8. Rendering is not authority: host services remain responsible for authorization, persistence, tenancy and operational truth.

## Spatial coordinate contract

Before enabling volumetric authoring, formalize a world coordinate frame and unit policy shared by all views:

- Right-handed world coordinates with **X = east/right, Y = north/forward, Z = up** as the default convention; adapters must explicitly declare any alternate source convention.
- Explicit units on document/site coordinate frames. Never silently assume metres or reinterpret existing Studio geometry.
- Local transforms are relative to a stable parent; world transforms are derived through the hierarchy.
- Define transform composition, rotation order, precision/tolerance, bounds and serialization semantics in the spatial-core contract.
- A 2D document remains valid: its objects may have a default plane/elevation and zero depth until a domain or authoring operation supplies volumetric dimensions.
- Floors/levels have explicit elevations and relationships; do not infer vertical position from display order alone.

The existing Studio metre-to-Core logical-unit 1:1 adapter is a compatibility policy. It must not be silently changed by this coordinate contract.

## Perspective model

Expose a small, renderer-neutral view model:

- `DigitViewMode`: `plan2D`, `scene3D`, `isometric`.
- `DigitCameraState`: position/target or equivalent pose, orientation, projection, field of view or orthographic scale, near/far clipping and optional constraints.
- `DigitProjection`: `orthographic` or `perspective`.
- `DigitViewportState`: viewport dimensions, device scale and safe-area-aware presentation state.
- `DigitViewPreset`: named camera/projection presets, including top, front, side, isometric and user-defined views where supported.

Keep these as pure value contracts in a view/visualization package, not in the canonical layout document. Avoid leaking any particular renderer's camera classes into public APIs.

Recommended defaults:
- Plan 2D: orthographic, top-down, Z-up world.
- Isometric: orthographic, fixed axonometric orientation with predictable axis angles; expose a documented default and allow controlled rotation only if it remains genuinely axonometric.
- Scene 3D: user orbit camera, perspective by default, with optional orthographic projection for technical inspection.

## Editing and synchronization

- All perspectives resolve the same stable spatial node IDs and the same canonical document revision.
- 2D placement edits update the shared model and are immediately reflected in 3D/isometric.
- 3D manipulation is allowed only for properties represented by the shared spatial model. Translate/rotate/scale operations must pass through the same editor transaction/history and validation path as 2D.
- Planar-only objects must not acquire arbitrary depth through renderer-local state. Volumetric edits require explicit model fields and validation.
- A view-mode change is not an edit transaction and must not create an undo entry.
- Selection and focus should remain stable when switching views where the target node is visible; otherwise preserve selection while making visibility/focus explicit.
- Snapping, constraints, hierarchy, lock/visibility and permissions must have consistent semantics across views.
- Domain renderers provide visual representations only. They do not fork hit-testing identity, document ownership or generic transform behavior.

## Rendering and asset capability boundaries

- Keep the 2D renderer available as a lightweight path with no 3D runtime dependency.
- Put scene graph adaptation, camera controls, 3D picking, lighting/material handling and 3D resource lifecycle behind an optional visualization-3D package.
- Reuse the versioned Digit asset system. A placed asset may provide 2D symbol, isometric representation and 3D model variants under one asset identity/version contract.
- Support graceful fallback: missing 3D model renders a placeholder/2D symbol and never makes the document unloadable.
- Load large models lazily; cache by immutable asset version; dispose GPU resources deterministically; avoid retaining renderer objects in document state.
- Define mobile quality tiers (low/medium/high), level-of-detail, instancing/batching, texture budgets, frame-time and memory budgets before shipping large-scene features.
- Keep renderer choice behind an adapter. Select a concrete Flutter/web rendering technology only after a focused capability, platform, licensing, maintenance and performance spike.

## Interaction and accessibility

- Mobile-first controls: explicit mode switcher, accessible orbit presets, reset camera, fit-to-content, zoom controls and a predictable way back to plan view.
- Desktop/web may add mouse orbit, pan, wheel zoom and keyboard navigation without changing the document contract.
- Provide touch-friendly object selection and avoid requiring precision gestures for essential operations.
- Respect reduced-motion preferences; camera transitions are optional and must not block interaction.
- Provide semantic labels and a non-3D route to every essential operation.

## Package ownership (target boundaries)

- Spatial core: coordinate frames, units, geometry, hierarchy, stable identities and document semantics.
- Editor core: renderer-neutral selection, commands, transform transactions, constraints and history.
- 2D visualization: plan renderer and lightweight overlays.
- 3D visualization: optional scene adapter, cameras, projection, picking and GPU resource lifecycle.
- Editor/Studio host: mode switcher, view presets, responsive composition and shared editor session.
- Domain packs: asset variants, domain-specific geometry constraints, renderers and inspectors.
- Runtime adapters: timestamped operational projections and overlays.

These are ownership boundaries, not a mandate to create duplicate packages. Audit the current package graph and extend existing packages where appropriate.

## Delivery sequence

### MP0 — Contracts and compatibility
- Agree coordinate convention, units, transform semantics and view-state ownership.
- Add architecture/ADR and fixtures for 2D documents, multi-floor elevations, hierarchy and unknown extension data.
- Prove existing 2D serialization and Studio sidecar round-trips remain unchanged.

### MP1 — Multi-view shell and 2D/isometric projection
- Add renderer-neutral view mode/camera contracts.
- Add isometric orthographic projection of existing shared 2D geometry, including elevation and layer ordering.
- Add mode switching, fit-to-content and camera reset without introducing a 3D engine dependency.
- Verify selection identity and no history mutation on mode changes.

### MP2 — Optional 3D scene adapter
- Add a separately consumable 3D visualization capability.
- Map canonical geometry and asset variants into a scene graph.
- Implement camera controls, picking and fallback rendering.
- Keep 3D packages out of 2D-only dependency resolution.

### MP3 — Volumetric authoring
- Add explicit depth/height/volume semantics and validated 3D transforms to shared spatial contracts.
- Route 3D edits through the canonical editor command/history/session.
- Add cross-view round-trip tests for move, rotate, resize, elevation and hierarchy.

### MP4 — Production performance and domain packs
- Profile representative restaurant, factory and parking scenes on supported mobile devices and desktop/web.
- Add LOD, instancing, asset streaming, resource disposal and quality tiers as evidence requires.
- Add domain-specific asset variants and operational overlays without domain logic entering core.

## Acceptance criteria

- A single fixture document opens in 2D, 3D (when the optional capability is installed) and isometric without ID or schema changes.
- Switching views does not modify the document revision or create undo entries.
- A supported edit in any perspective updates the same document and appears consistently in all other perspectives.
- 2D-only applications build and run without the 3D dependency.
- Missing 3D assets degrade gracefully.
- Studio sidecar, unknown fields, domain properties and runtime state remain lossless and correctly separated.
- Mobile performance, accessibility and memory budgets are measured on representative hardware; do not claim performance from desktop-only tests.
- CI validates package graph, format, analysis, unit/widget tests and cross-package compatibility.

## Explicit non-goals

- No second 3D document/editor model.
- No mandatory 3D renderer for every Digit consumer.
- No renderer-specific scene objects in persisted documents.
- No forced conversion of all 2D assets into meshes.
- No simulation/physics engine, BIM authoring suite or CAD replacement as a prerequisite for the first multi-view release.


## Implementation status — MP0/MP1 first slice

The first implementation slice adds `DigitCoordinateFrame`, `DigitCoordinateUnit`, `DigitViewMode`, `DigitProjectedPoint` and `DigitIsometricProjection` to the platform-neutral Core API. The projection maps the existing top-left-origin 2D plan plane into a deterministic orthographic axonometric plane; it does not alter the stored 2D coordinates or document schema.

Studio exposes 2D and Isometric modes through its toolbar. The isometric preview projects the same Studio elements, including their existing plan rotation and selection highlight. Its default extrusion is explicitly illustrative (0.6 current plan units) because the current Studio element schema has footprint width/depth but no canonical vertical dimension. It is not 3D authoring, and does not persist a synthetic height. The 3D control is intentionally disabled pending MP2.

The coordinate frame defaults to logical units in Core. Studio's existing metre-based document remains metres at the Studio boundary; this work does not rewrite legacy values or claim a universal metre-to-Core conversion. The next slice must add explicit adapter conversion and transform-composition semantics before volumetric editing.


## Implementation status — MP2 optional renderer slice

The new `digit_visualization_3d` package is an optional Flutter Scene adapter. Its public input, `DigitSceneBox`, is a renderer-facing visualization DTO with a stable node ID, explicit center/elevation, positive width/depth/height and ARGB tint. It is not a persisted spatial entity and does not replace the canonical document model. Hosts are responsible for mapping authoritative document geometry into these DTOs; a missing or unknown 3D representation must be handled by the host as a placeholder/fallback rather than changing document validity.

The adapter maps Digit coordinates (X east, Y north, Z up) to the renderer's Y-up coordinates at one boundary, creates retained cuboid scene nodes, caches geometry/material instances across camera-only rebuilds, and supports orbit, pinch/dolly and wheel zoom. Semantic labels can invoke the host's stable-ID selection callback. Renderer camera and resource state remain local to the adapter.

The package is not referenced by Core, Editor or the existing 2D Studio package. Consumers opt in by depending on `alhambra_digit_visualization_3d`. This preserves 2D-only dependency resolution. Flutter Scene currently requires Flutter 3.47.6 or newer; native runners must enable Flutter GPU, while web uses its WebGL2 backend. This minimum is isolated to the optional package and does not raise the minimum for 2D packages.

This is an MP2 foundation, not completion. Canonical pointer raycast picking, imported asset/GLB mapping and fallback, floor/hierarchy support, host-level Studio integration, explicit disposal/resource stress tests, mobile profiling and quality tiers remain open. The view is read-only. No 3D transform is sent to Digit document history; volumetric authoring remains gated on MP3.


### MP2 follow-up — versioned model inputs and graceful fallback

The optional renderer accepts `DigitSceneAsset` visualization descriptors alongside primitive boxes. These descriptors carry a stable scene-node ID, host-resolved application asset-bundle path, placement, axis-aware scale and explicit placeholder bounds. They are not persisted Digit asset records: the host remains responsible for resolving the canonical Digit asset ID/version, authorization, bundle/download/cache policy and any source metadata. The adapter intentionally rejects remote URL paths; network acquisition belongs to a host asset service and should pass verified bytes or a local, version-pinned source through an explicitly designed future loader.

Flutter Scene's declarative `SceneModel` handles loading and mounting. A cuboid placeholder is shown during loading and on failure, using explicit visualization bounds. The fallback does not assert physical geometry and must not be written to the document. Model scale is converted at the same Z-up to Y-up boundary as primitive geometry. Scene IDs are unique across primitive and imported model nodes. Static scenes use on-demand rendering with a small settle count; camera gestures wake the view. Host applications configure the Flutter Scene asset build hook and include the model paths in their asset manifest.

This remains visualization-only. A future picking pass must map renderer hits to stable Digit node IDs and route selection to the shared editor session; it must not add a parallel renderer-owned selection model.


### MP2 follow-up — pointer picking and shared selection boundary

The optional 3D adapter now raycasts pointer taps against the rendered scene.
It converts the local logical-pixel position through the active camera's
screen-to-ray API, asks the scene for the nearest geometry hit, then walks the
hit node's parent chain to resolve a known Digit node ID. This handles imported
GLB files whose intersected mesh names are renderer-local while the owning
`SceneModel` root carries the Digit ID. Unknown renderer names are ignored.

Pointer taps are filtered separately from camera gestures: a small movement
threshold distinguishes taps from orbit drags, and multi-pointer gestures are
excluded so a pinch cannot accidentally select an object. Semantic selection
continues to use the same callback. Both paths report only stable IDs through
`onNodeSelected`; they do not create a renderer-owned selection store. The
host must connect this callback to the shared editor session, preserving
selection across 2D, isometric and 3D.

This is pointer selection, not volumetric authoring. No transforms, document
revisions or history entries are produced by a pick. The next validation slice
must exercise pointer picking in widget tests and on supported Flutter Scene
platforms, including GLB nested-node hits and camera-drag non-selection.


### MP2 follow-up — explicit multi-level visualization

The optional 3D adapter now accepts explicit `DigitSceneLevel` descriptors.
Each level supplies a stable ID, plan extents and an absolute world-space
finished-floor elevation. Level-scoped primitive boxes and imported assets
carry the matching `levelId`. The renderer validates references and never
derives vertical coordinates from list order, labels or UI tab position.

Visible levels may render a thin floor slab with its top face at the declared
elevation. `visibleLevelIds` is presentation-only filtering: null means all
declared levels, an empty set hides all level-scoped objects, and unscoped
objects remain global. Hiding floor slabs is independent of hiding their
contents. Camera bounds are recomputed from the visible floors and objects.
Level slabs are not selectable document nodes and are not persisted geometry.

This is intentionally an adapter contract, not a new canonical floor schema.
The host maps its authoritative level identity, elevation, extent and node
membership into these descriptors. The current flat `DigitDocument` model
and Studio sidecar schema have not been changed; a later spatial-core milestone
must audit their existing extension/versioning and migration contracts before
introducing persisted parent/level relationships. Multi-level 2D and isometric
rendering, cross-view level controls, and full host integration remain follow-up
work.


### MP2 follow-up — optional Studio 3D host composition

Studio now exposes an optional `Studio3DViewBuilder` injection point through
`StudioScreen.scene3DBuilder`. The 2D Studio package does not import or
depend on Flutter Scene. If no builder is supplied, the 3D toolbar option
remains disabled; an application opts in by adding the separate
`alhambra_digit_studio_3d` package and passing
`buildDigitStudio3DView`.

The adapter maps the current Studio layout into the existing 3D DTOs: stable
element IDs, center positions, plan footprints, one explicit ground level and
a small illustrative extrusion. The current Studio schema does not yet own
canonical physical height or persisted floor-level records, so the extrusion
and ground slab are presentation-only. The adapter does not infer floors from
element order or labels and does not write these values into Studio JSON.

Selection remains host-owned. The Studio builder receives the current
`selectedIds`, passes them into the renderer for selected-box highlighting,
and routes a 3D pick back to `StudioController.selectOnly`. The adapter
creates no second document, selection store, history or command system.
Parent/child metadata is retained by Studio but is not yet represented as
transform parenting in the 3D scene graph; multi-floor Studio authoring,
domain asset variants, operational overlays and volumetric edits remain
separate follow-up work.

The optional adapter has its own format/analyze/test workflow and requires
Flutter 3.47.6+, while the base Studio package keeps its existing lower
Flutter constraint. This preserves 2D-only dependency resolution.


### MP2 follow-up — Studio plan coordinate conversion

The Studio adapter treats the existing layout as a top-left-origin, Y-down
plan. Each element's stored position is its footprint origin, not its center.
The adapter therefore maps it to the Digit center-based X-east/Y-north frame
using `centerX = position.x + width / 2` and
`centerY = -(position.y + depth / 2)`. The ground descriptor is centered at
`(canvasWidth / 2, -canvasDepth / 2)`. Studio's clockwise yaw is negated at
the boundary. These conversions are presentation-only: persisted Studio
coordinates and JSON remain unchanged. Mapper tests cover a non-zero origin,
non-square footprint and non-zero rotation.

Camera fitting uses the same yaw-adjusted axis-aligned half-extents as target
calculation, preventing rotated layouts from being framed using unrotated
footprints.


### MP3 foundation — shared level view contract

Core now defines `DigitLevelDescriptor` and `DigitLevelVisibility` as renderer-neutral presentation contracts. A descriptor carries a stable level ID, a plan-space footprint and an absolute finished-floor elevation in the same unit as the plan. Visibility semantics are shared: null means all declared levels, an empty set hides all level-scoped nodes, and nodes without a level ID remain global.

These types are transient view inputs, not canonical persisted level entities. Studio's current flat layout and its `parentId` containment relationship remain unchanged. Hosts must map authoritative level data into descriptors and must not infer floor membership from containment, display order or labels. The same descriptor and visibility policy can now be consumed by plan, isometric and optional 3D adapters without introducing renderer dependencies into Core.

The next slice should wire this shared policy into Studio's 2D/isometric and 3D composition, preserve the host-owned selection set across view changes, and add cross-perspective tests. Persisted level relationships and volumetric editing remain gated on an explicit schema/versioning and migration design.


### MP3 follow-up — Studio multi-level view composition

Studio accepts host-owned `DigitLevelDescriptor` values plus an explicit
`StudioElementLevelResolver` mapping stable element IDs to level IDs. It does
not persist this mapping or infer it from the legacy `parentId` containment
field. The host may change visible levels through the toolbar; the controller
keeps that set transiently, outside layout JSON, document revisions and
undo/redo history. Selection remains a single host-owned stable-ID set and is
not cleared when a level is hidden or a perspective changes.

The 2D plan filters level-scoped elements with the shared Core visibility
policy and outlines each visible level's plan bounds. Isometric uses the same filtered element set, maps each element to its
level's absolute elevation, and projects each visible level's plan bounds at
that elevation. Global/unscoped elements remain visible. The optional
`buildDigitStudioMultiLevel3DView` builder maps the same descriptors to
`DigitSceneLevel`, maps each element to its level elevation, and forwards the
same visibility IDs to `DigitScene3DView`.

The original four-argument `Studio3DViewBuilder` remains available for
single-level integrations. Hosts with multiple levels must opt into
`multiLevelScene3DBuilder`; the base Studio package remains independent of
the optional 3D package. No Studio JSON/schema changes are made.


### MP3.2a — Isometric selection parity

Studio's isometric preview now resolves pointer taps against the projected faces
of the same visible layout elements it paints. The hit test uses the same
orthographic projection, fit-to-content scale, viewport offset, per-element
rotation and absolute level elevation as the painter. It checks the top face
and the two rendered side faces, then resolves overlapping hits in reverse
paint order so the visually topmost element wins.

A successful hit reports the existing stable element ID to the
`StudioController`; a tap on empty projected space clears selection. The
isometric renderer does not create a second selection store and does not write
geometry, revision or undo history. Floor outlines remain non-selectable.

This slice intentionally does not yet add projected marquee selection,
isometric drag/resize, or 3D selection parity. Those require shared editor
gesture/command routing rather than adding a competing interaction system to
the painter. The optional 3D renderer's CI baseline must also be green before
its cross-perspective parity is considered complete.


## Spatial document v2 design gate

Before implementing MP3 volumetric authoring, follow the [Spatial Document v2 contract](spatial-document-v2-contract.md). In particular, do not add a second XY translation beside the current planar rectangle or move Studio's existing `parentId` sidecar into Core without a versioned migration. The contract defines hierarchy validation, TRS composition, shear-aware preserve-world reparenting, schema migration and paired history requirements.

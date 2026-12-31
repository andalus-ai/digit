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


29. **One document, multiple projections.** 2D plan, 3D scene and isometric are views over the same canonical spatial document—not separate editors or duplicated object models. View/camera/viewport/selection/render state is transient presentation state and must not enter canonical document serialization by default.
30. **3D remains optional.** 2D-only consumers must not depend on a 3D renderer, GPU feature or 3D asset. Put scene adaptation, cameras, picking and renderer resource lifecycle behind an optional visualization boundary; keep renderer-specific types out of spatial core and editor-core contracts.
31. **Coordinate frames and units are explicit.** Use the documented Digit world/local frame and unit policy. Preserve existing Studio metre-to-Core 1:1 compatibility; never silently reinterpret persisted geometry. Floors have explicit elevations, not display-order-derived Z values.
32. **Shared editing semantics across views.** Any supported 3D transform must use the same stable IDs, validation, command/transaction and history path as 2D. Switching view/camera creates no document mutation or undo entry. Domain renderers do not own generic hit-testing identity or transforms.
33. **Isometric is a projection, not a second model.** Prefer deterministic orthographic axonometric projection. Do not persist renderer-specific scene objects or manufacture 3D depth from planar-only geometry.
34. **Graceful 3D fallback and measured performance.** Missing model variants must not make documents unloadable. Load models lazily, dispose GPU resources deterministically and validate mobile memory/frame-time budgets on representative devices before claiming production readiness. See [multi-perspective visualization architecture](docs/architecture/multi-perspective-visualization.md).


35. **Plan-to-isometric projection preserves legacy documents.** Treat Studio's current 2D coordinates as top-left-origin plan coordinates and convert only in the projection adapter. Do not rewrite persisted x/y values or silently change the existing metre-based Studio schema. The current MP1 extrusion is visual-only and must never be serialized or treated as authoritative physical height.
36. **View mode is presentation state.** Switching between 2D and isometric must not create a document revision, persistence write or undo entry. 3D must remain unavailable until its optional renderer and geometry contract are implemented; do not expose a nonfunctional 3D mode as if it were ready.


37. **Optional 3D package stays opt-in.** Keep `digit_visualization_3d` separate from Core, Editor and the 2D Studio dependency graph. It may own Flutter Scene, GPU resources, renderer coordinates, camera controls, scene DTOs and pointer raycasts. Hosts map canonical stable IDs and authoritative geometry/assets into the adapter; never serialize renderer nodes/cameras or invent physical dimensions. Resolve imported mesh hits to known Digit IDs and route pointer/semantic selection through the same host callback. Keep 3D read-only until MP3 routes validated transforms through shared editor commands/history.

38. **Ray picking stays renderer-neutral and frame-explicit.** Resolve scene intersections in Digit's documented X-east/Y-north/Z-up frame against authoritative geometry bounds. Normalize ray direction, return nearest forward hit and stable node ID, and keep screen-to-world camera conversion at the renderer/host boundary. Do not treat axis-aligned visualization boxes as authoritative rotated/imported-mesh bounds; add those only with explicit transforms and compatibility tests.

39. **3D screen picking crosses an explicit coordinate adapter.** Use the active camera's screen-to-world ray and actual viewport size, then convert Flutter Scene's Y-up frame into Digit's X-east/Y-north/Z-up frame at the optional visualization boundary. Keep Digit Core and persisted geometry renderer-neutral. A tap may select the nearest hit; do not route camera drags or transient pointer state into document history.


40. **Bind shared Studio canvases through the host controller.** New Studio shared-editor routes must use `DigitStudioHostEditor` with `DigitStudioHostController`, not pass the underlying `DigitStudioEditorSession` directly. The host owns document commits, stale-revision checks, selection, undo/redo and replacement; the widget listens to host notifications. Keep `DigitStudioSharedEditor` only as a lower-level compatibility adapter for hosts that intentionally manage notifications and selection themselves. Do not allow a mounted route to maintain a second writable `LayoutSchema` or history stack.


41. **Grid visibility and grid snapping are independent editor controls.** `LayoutEditorCanvas.showGrid` controls only grid painting; `snapToGrid` controls geometry snapping. A host preference that disables snapping must not implicitly hide a visible grid. Keep standalone snapping enabled by default for backward compatibility.

42. **Shared-editor widget tests target the real canvas hit region.** The editor includes toolbars and side panels around its canvas; do not calculate pointer positions from the outer host container. Locate the `GestureDetector` that owns the canvas scale gesture (`onScaleStart`/`onScaleUpdate`/`onScaleEnd`) and derive tap/drag coordinates from that surface. Avoid ambiguous `find.byType(CustomPaint)` lookups when multiple painters are present.
43. **Keep the Studio adapter on the canonical Core document type.** Files that name `LayoutDocument`/`LayoutNode` aliases must import `alhambra_digit_core` directly rather than relying on transitive exports from the Flutter editor package. Keep the private canvas adapter's constructor aligned with the actual `LayoutEditorCanvas` API and avoid duplicate presentation arguments or duplicate history-mode configuration.


44. **Studio multi-level presentation uses host-owned mappings.** Pass explicit `DigitLevelDescriptor` values and a stable-ID-to-level resolver into `StudioScreen`. The resolver is authoritative for membership; never infer levels from `parentId`, list order or labels. Level visibility is transient controller state, never document JSON or undo history. Keep the legacy four-argument 3D builder source-compatible; use `multiLevelScene3DBuilder` and `buildDigitStudioMultiLevel3DView` when levels are supplied so visibility and absolute elevations are shared across perspectives.


45. **Core and Studio sidecar edits share one paired history.** Any design-time mutation of Studio-owned hierarchy or metadata must commit a complete `DigitStudioDocument` snapshot through `DigitStudioEditorSession`; Core geometry and sidecar-only changes advance the same monotonic document revision and share one undo/redo stack. Sidecar commands must validate stable node references and hierarchy cycles before committing. Undo/redo restores Core data and sidecar data atomically. Operational status, telemetry, freshness and other live runtime projections must never enter this design-time history.


46. **Arrange, layers and generators use existing Core transactions.** Studio must adapt Core's existing group/ungroup, duplicate and reorder operations rather than implement a second spatial engine. Keep parent hierarchy in the paired Studio sidecar, validate batch parent changes for cycles, and commit Core plus sidecar changes atomically. Cascade deletion must remove descendants without dangling child references. Duplicates get new editor IDs and must not copy business-entity bindings or live operational status. Domain generator algorithms stay in domain packs; generated placements enter the document as one host transaction and one undo step. Layer presentation is a projection over stable IDs and persisted parent links, not a separate writable tree.
## Gesture and renderer integration validation
- Widget drag tests must move far enough beyond Flutter's touch slop to reliably exercise scale/drag recognizers; assert the resulting geometry and exactly one host revision.
- Keep Flutter Material and `flutter_scene` material namespaces unambiguous in the optional 3D renderer. Convert Flutter pointer coordinates to the scene API's `Vector2` and `Size2D` types at the renderer boundary.

48. **Persist the paired Studio payload, not a Core-only projection.** Save/load adapters must use the complete DigitStudioDocument JSON export so hierarchy, domain metadata, runtime sidecar fields and unknown extensions survive. Save acknowledgement must include the captured host generation, document ID and revision; reject stale acknowledgements after concurrent edits or any document replacement, including a replacement with the same ID and revision. Loading must decode the full payload before atomically replacing the active session. Storage provider, tenant scope, authorization, trusted timestamps and durable transactions remain host responsibilities.



50. **Roll out the paired editor as an explicit opt-in route first.** The paired route must create one `DigitStudioHostController`, render `DigitStudioHostEditor`, and use `PairedLayoutRepository` through `DigitStudioPersistenceCoordinator`. Never mix legacy `StudioController` mutations or typed-only save/load calls into that route. Confirm unsaved changes before replacing a document; keep the legacy `StudioScreen` as the default until command, inspector, generator, responsive, accessibility and persistence parity plus all quality gates pass.


51. **Paired inspector and layers must mutate the paired host only.** Inspector edits use `DigitStudioHostController` commands and its single history; layer selection is transient, while reorder is one host document transaction. Do not route paired widgets through `StudioController`, mutate `LayoutSchema` directly, or write operational status/telemetry into Core history. Disable design mutations in Operation Viewer mode and respect node locks.


52. **Paired domain generators replace through one paired transaction.** Resolve generators from the existing `GeneratorRegistry` and keep their algorithms in Studio/domain. Applying a generated schema must preserve the active document ID/domain, update generated Core nodes plus hierarchy and canvas/grid sidecar metadata in one undoable paired history entry, and must not copy prior business bindings or live operational status. Never mutate the read-only `LayoutSchema` projection or reset history to apply a generator. Generator actions are disabled outside Design mode.


53. **Paired editor keyboard commands route through the host.** In host-controlled canvas mode, disable canvas-local document shortcuts and route commands through `DigitStudioHostController` so hierarchy sidecars, selection and paired history remain coherent. Support platform command modifier (Control or Meta): Save, Open, Undo, Redo, Duplicate, Group/Ungroup; support Delete/Backspace for cascade deletion. Do not intercept native text-editing shortcuts while an `EditableText` owns focus. Keep keyboard routing out of Core and generic editor packages; preserve standalone canvas shortcuts for self-managed consumers.


54. **Paired Studio responsive composition preserves one editor and document.** Below 720 logical pixels, keep the shared canvas primary and open Palette, Inspector and Layers as modal bottom sheets. Tablet uses narrower, explicitly collapsible side panes; desktop keeps persistent side panes with width-appropriate sizing. Breakpoints may change presentation only: never create another host/session/history, change world geometry or units, or route commands around DigitStudioHostController. Test compact, tablet and desktop constraints, including scrollable panels and accessible navigation labels.


55. **Paired Studio accessibility is part of interaction parity.** Every icon-only action needs a meaningful tooltip/semantic label; numeric controls must expose their visible label as the input's semantic label and provide at least 48×48 logical-pixel stepper targets. Keep layer rows comfortably touchable and announce selected state/reorder affordances. Palette additions and modal dismissal need descriptive semantics. Preserve native text editing shortcuts and the single host-owned document command/history path. Automated semantics tests do not replace VoiceOver/TalkBack and keyboard-only manual verification.
55. **Spatial schema v2 is a separate model and codec.** Keep `DigitSpatialDocument` and `DigitSpatialNode` separate from planar `DigitDocument`/`DigitNode`; never add a competing 3D position beside `DigitRect`. Require an explicit coordinate-frame ID and unit. Validate all parent references and cycles before activation. Compose local-to-world affine matrices as parent-world × local using the documented row-major/column-vector convention; preserve shear in affine results and never silently decompose it to TRS. Keep canonical schema v1 unchanged. V1 migration must be explicit, deterministic, preserve the 2D pivot/plan geometry and metadata, and never invent height, units or parent links. Studio sidecar hierarchy remains a compatibility source until a paired migration and history path is implemented.


56. **Restore paired Studio command focus after modal workflows.** Compact Palette/Inspector/Layers sheets may temporarily own focus, but after dismissal the paired host keyboard command scope must regain focus. Do not route document commands through a second focus handler or canvas-local history. Test a host command after a compact sheet closes; preserve native text-editing shortcuts while editable controls are focused.


47. **Spatial reparenting is an atomic transform operation.** Core v2 parent changes must validate the complete final graph before returning a new immutable document. Preserve-local leaves local TRS unchanged. Preserve-world computes `world(newParent)^-1 × world(oldNode)` and must reject singular, reflected, or sheared results that cannot be represented by positive-scale TRS. Never approximate or silently drop shear. Batch reparent validity must not depend on map iteration order. Do not route these v2 operations through Studio's legacy planar paired session until sidecar migration and v2 paired history are explicitly implemented.


57. **Canvas nodes are individually discoverable to assistive technology.** The shared 2D canvas must expose every visible node as a semantic target using its stable editor ID and meaningful name/kind. Semantic bounds follow the same transformed world geometry and viewport as the painter. Selection actions route through the existing canvas selection callback; locked or invisible nodes must not be actionable. Keep semantic overlays presentation-only: never add document fields or a parallel selection/history model. Cover visible, selected, locked, rotated and viewport-transformed nodes with semantics/widget tests.

58. **Spatial deletion and subtree duplication are explicit and atomic.** Core v2 deletion must require a declared policy: reject when surviving children would be orphaned, or cascade through the complete descendant closure. Subtree duplication must use a caller-injected stable-ID generator, validate the entire allocation batch before returning, remap all internal parent references, and make copied roots independent of their original external parents unless a destination parent is explicitly supplied. Clear domain-entity bindings by default. Do not generate random IDs inside Core or change planar schema v1/legacy Studio history.

59. **3D value primitives do not imply a volumetric document.** Keep `DigitVector3`, `DigitQuaternion`, `DigitSpatialTransform` and `DigitSpatialGeometry` as renderer-neutral values until the versioned spatial document, codec migration and paired Studio history are implemented. Never attach them beside planar `DigitRect` as competing placement sources. Missing height means unknown/not authored; it is not zero clearance. Reject non-finite values, non-unit/non-canonical quaternions and non-positive scale. Do not claim hierarchy, world-transform composition or volumetric editing from these primitives alone.


60. **Studio v2 migration has one hierarchy authority and separates runtime state.** Migrate legacy `parentId` values explicitly into `DigitSpatialDocument` using a caller-supplied coordinate frame/unit; reject missing parents, self-links and cycles rather than repairing them. The versioned Studio sidecar may retain root and per-node extension metadata, but must not duplicate Core-owned geometry, hierarchy, visibility, locks, entity bindings or properties. Extract operational status into a runtime projection outside design-time snapshots/history. Pair the v2 spatial document and non-spatial sidecar in one immutable session snapshot and one monotonic undo/redo history. Keep the legacy planar adapter, JSON contract and session unchanged until migration fixtures, persistence and interaction parity pass.


61. **Spatial v2 persistence is a separate versioned artifact.** Persist the Core spatial-document codec and Studio sidecar codec together in one validated bundle through `SpatialLayoutRepository`; do not round-trip v2 through `LayoutSchema` or overwrite legacy v1 records. Loads must decode and validate the complete bundle before replacing a session. A save may acknowledge only the exact session generation and revision it captured. Runtime status is not part of design-time history or the v2 bundle. Keep production backend support opt-in until a real backend adapter and migration fixtures exist.
57. **Canvas nodes are keyboard reachable and paired movement is host-owned.** Expose each visible node as a focusable semantic target with stable ID, label, lock state and selection state. Focusing an unlocked node updates transient host selection only. Arrow keys move the selected unlocked nodes through one `DigitStudioHostController` transaction; default movement uses the active grid step when snapping is enabled (otherwise one world unit), and Shift multiplies the step by ten. Locked nodes never move. Preserve native text-editing keys and keep all undo/redo in paired history.


60. **Paired keyboard geometry remains host-owned.** Route Alt+Arrow resize and Q/E rotation from the paired Studio screen through `DigitStudioHostController`; never enable canvas-local geometry shortcuts in host-controlled mode. Resize and rotate the complete selected visible/unlocked set in one immutable Core transform transaction and one paired history entry. Resize dimensions must remain at least one logical unit; rotation applies a relative delta around each node's authored pivot. Preserve native text editing, design-mode guards, sidecar metadata and undo/redo. Test exact deltas and one-step undo for both commands.

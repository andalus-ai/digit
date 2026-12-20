# Digit Editor

Optional Flutter presentation package for the shared layout document and framework-neutral interaction contracts.

## History ownership

`LayoutEditorCanvas` supports two explicit policies through
`DigitEditorHistoryMode`:

- `selfManaged` (default) keeps the canvas-local `LayoutDocumentHistory`
  and the Undo/Redo toolbar for standalone editor applications.
- `hostControlled` does not create a private history or render local
  Undo/Redo controls. Each completed document operation is emitted once through
  `onDocumentChanged`; transient pointer previews are not emitted as commits.
  Undo/Redo shortcuts are left unhandled so the host can route them to its own
  session/history.

Use host-controlled mode when embedding the canvas in Studio or another
application that already owns document history, persistence and concurrency.
The host supplies the latest immutable document snapshot after commits or
undo/redo. Selection and viewport remain editor-session UI state; they are not
duplicated in the host document history.

## Current canvas

- Renders generic layout-node rectangles and namespaced kind labels through an optional editor-scoped renderer registry.
- Supports tap selection and Shift+tap multi-selection; Shift+tap toggles a node in or out of the selection.
- Supports dragging one or many selected nodes as one gesture and one history commit, plus empty-space pan and two-pointer pinch zoom.
- Supports optional grid display, grid-snapped movement, smart alignment snapping and transient alignment guides.
- Supports four-corner single-node resizing and four-corner multi-selection group resizing. Group resize preserves relative geometry using a common X/Y scale and commits one document revision.
- Shows a selection outline and corner handles for the active selection. Handle hit targets are larger than their visible affordances to support touch input.
- Provides six alignment commands and horizontal/vertical equal-gap distribution in a horizontally scrollable toolbar when multiple nodes are selected.
- Emits one immutable document update after a completed move, resize or arrange command.
- Exposes a canvas-level semantic description for assistive technology.
- Accepts host-provided initial scale, minimum scale and translation for physical coordinate systems such as Restaurant millimetres.

## Arrange commands and keyboard access

The toolbar offers Align left, Center H, Align right, Align top, Center V, Align bottom, Distribute H and Distribute V. Distribution requires at least three selected nodes. Alignment preserves node sizes; distribution preserves sizes and outermost positions while making edge gaps equal.

When the canvas has keyboard focus and at least two nodes are selected, these shortcuts are available:

| Shortcut | Command |
| --- | --- |
| Ctrl/Cmd + Shift + L | Align left |
| Ctrl/Cmd + Shift + C | Center horizontally |
| Ctrl/Cmd + Shift + R | Align right |
| Ctrl/Cmd + Shift + T | Align top |
| Ctrl/Cmd + Shift + M | Center vertically |
| Ctrl/Cmd + Shift + B | Align bottom |
| Ctrl/Cmd + Shift + H | Distribute horizontally |
| Ctrl/Cmd + Shift + V | Distribute vertically |

The visible toolbar remains the primary touch-friendly command surface; shortcuts are an additional path, not a requirement.

## Multi-selection, resize and snapping

Selection is editor-session state, not persisted domain state. Dragging any selected node moves the entire selected set by the same world-space delta. Dragging a group corner scales each selected node's position and dimensions relative to the group's bounding rectangle. The opposite group corner remains fixed; the target bounds are constrained to a positive minimum extent.

The editor applies grid snapping first, then alignment snapping to the translated selection bounds. Alignment candidates exclude selected nodes and use a world-space threshold (alignmentSnapThreshold, default 8). The nearest eligible candidate is selected independently per axis. Guides disappear when the gesture ends.

## Layer panel

The shared editor includes a layer panel listing nodes in draw order. Reorder layers to change z-order; toggle visibility to hide/show a node; toggle locking to prevent direct selection and geometry editing. Layer metadata is part of the immutable in-memory document, so changes are undoable through the editor history when committed. The canonical `alhambra.layout.document` v1 codec round-trips these flags. The legacy codec remains a lossless legacy-payload passthrough and does not add these fields to legacy payloads. Hidden and locked nodes remain in the document and retain their IDs and domain bindings. Duplicating a node creates a visible, unlocked visual copy with a new editor ID and no domain entity binding.

The layer panel uses generic node kind and ID labels. Human-friendly naming, folders/groups, background/image assets, opacity, bulk layer operations and persistent asset references are intentionally deferred until their schema and asset lifecycle are defined.

## Object management and history

The shared editor exposes object rename, multi-object duplicate/delete, flat grouping/ungrouping, and local undo/redo. Object names are optional editor labels; component kind remains the extension dispatch key. Group IDs are editor-only flat visual grouping metadata, not nested domain relationships or operational aggregates. Group, ungroup, duplicate and delete commands commit atomically as one document revision. Duplicates receive new editor IDs, retain visual properties and display labels, reset visibility/locking to visible/unlocked, and deliberately clear domain entity bindings and group membership.

Toolbar actions are touch-accessible. Keyboard shortcuts: Ctrl/Cmd+D duplicates; Ctrl/Cmd+G groups; Ctrl/Cmd+Shift+G ungroups; Delete/Backspace deletes; Ctrl/Cmd+Z undoes; Ctrl/Cmd+Y redoes. Rename is available through the toolbar dialog. Hosts may supply `createEditorId(prefix)` for their own ID strategy; the local fallback generates session IDs and is not a durable business identifier.

Undo/redo is local snapshot history only. The host receives every resulting document through `onDocumentChanged`; it remains responsible for durable persistence and conflict handling. The canonical v1 codec round-trips object names and flat group metadata. The legacy passthrough codec remains unchanged and does not encode these fields.

## Host-managed history

The canvas supports two explicit history modes through `historyMode`:

- `LayoutEditorHistoryMode.selfManaged` (default) preserves standalone behavior and the canvas-owned undo/redo stack.
- `LayoutEditorHistoryMode.hostManaged` disables the canvas history stack. The host supplies `canUndo`, `canRedo`, `onUndoRequested` and `onRedoRequested` from its authoritative session/history.

In host-managed mode, pointer previews remain local/transient and each completed document operation is emitted once through `onDocumentChanged`. The host validates the operation against the revision represented by the rendered session, commits its document and paired metadata atomically, then rebuilds the canvas with the accepted snapshot. Selection and viewport remain editor UI state; they are not copied into the host document session. The default self-managed mode remains source-compatible for existing consumers.

## Extension boundary

This is a generic fallback renderer, not a universal component renderer. POS, Dashboard and Restaurant extensions can register their own visual renderers through an immutable, editor-instance-scoped LayoutComponentRegistry. Inspectors, palettes, tools and domain validation remain extension/host responsibilities. The host owns persistence, IDs, authorization, tenant scope and server concurrency.

Arrange and resize operations change editor-node geometry only. They do not mutate domain entities or enforce Restaurant clearance, circulation widths, accessibility routes, walls, doors or table capacity; those remain Restaurant spatial-domain validations. The canvas does not own collaboration, realtime operational state, image/asset management, import/export UI or 3D rendering.

## Host-resolved asset previews (M14d)

The package exports LayoutAssetPreview and LayoutAssetPreviewResolver for
asset-library panels, palettes and inspector surfaces. Hosts inject an
authorization-aware resolver that resolves an exact immutable
`LayoutAssetVersionRef` and rendition ID to an ImageProvider. This versioned
presentation reference is distinct from the generic asset metadata
`DigitAssetReference`. The widget
handles loading, missing/error and image states, supports custom builders and
re-resolves when the asset version or variant changes.

CachingLayoutAssetPreviewResolver provides a bounded LRU cache keyed by asset
ID, version and variant. Hosts must invalidate on permission changes and clear
the cache on logout or tenant/workspace changes. It caches provider futures,
not decoded ui.Image objects; Flutter ImageCache owns decoded image lifecycle.

Do not perform I/O inside LayoutNodePainter or CustomPainter. The current canvas
remains synchronous; image/background node rendering is a later milestone
requiring explicit pre-resolved snapshots, hit testing and lifecycle design.


## Synchronous image and background rendering (M14f)

The canvas accepts optional `canvasBackground` and `resolvedImages` inputs.
A host resolves and decodes exact immutable asset versions before building
`LayoutResolvedImageSnapshot`; the canvas painter performs no I/O or decoding.
The host retains ownership of decoded `ui.Image` objects and controls their
disposal, invalidation and replacement. Do not share disposed images with a
subsequent paint frame.

Register `LayoutImageNodeRenderer.create(snapshot: ...)` for the namespaced
`layout.image` kind. Image nodes store their `LayoutImagePlacement.toJson()`
map under `properties['layoutImage']`. The renderer supports normalized crop,
contain/cover/fill, opacity, center rotation and horizontal/vertical flips.
Missing, malformed or unresolved assets render a neutral placeholder.

Canvas backgrounds are independent of node order and can be solid, linear
gradient, grid/dot/diagonal pattern or a resolved image. Pass a background and
snapshot together; when either is absent the existing canvas background color
continues to work. Background painting occurs in viewport/screen bounds before
the optional grid and world-space nodes.

This is a rendering bridge, not an asset lifecycle implementation. Hosts remain
responsible for authorization, exact-version resolution, asynchronous decode,
cache bounds, permission invalidation, logout/tenant clearing, image disposal,
portable export usage indexes and background persistence envelopes. The
renderer never reads a URL, file path or binary payload from node properties.


## Image and background inspectors (M14g)

Use `LayoutImageInspector(value: placement, onChanged: ...)` for placed image
presentation. It emits validated immutable placements for fit, normalized crop,
opacity, rotation, flips and export inclusion. Asset identity/version is
read-only; asset selection remains the host's asset-library responsibility.

Use `LayoutCanvasBackgroundInspector(value: background, onChanged: ...)`
for background kind, solid ARGB color, gradient angle, pattern/spacing and
image fit/opacity, plus export inclusion. Gradient stop editing and selecting
an image background asset remain host-provided workflows; the inspector
preserves the existing stop list and exact image reference.

Both widgets are callback-driven and do not persist or create history. The
host should translate each completed user interaction into one immutable
document/floor-envelope update and one undo-history entry. Place them in a
scrollable side sheet or bottom sheet on compact screens; use a persistent
inspector pane on wider layouts. Asset authorization, image loading and
background envelope persistence remain host responsibilities.


## Interactive image crop editing (M14h)

Use `LayoutImageCropEditor` for an already selected image placement. The host
may provide a pre-resolved preview widget; the crop surface itself performs no
asset lookup, decoding, persistence or authorization. Crop coordinates remain
normalized to the immutable source image and are independent of world-space
node geometry.

The overlay supports free crop, 1:1, 4:3 and 16:9 presets, corner-handle
adjustment and dragging the crop window. Aspect presets account for the source
image dimensions. Pointer movement emits transient `onPreviewChanged` values;
a completed drag emits one `onCommitted` value. Preset selection emits one
preview and one commit. The host should map only the committed value to one
document update/history entry; do not persist every preview frame.

Compose the widget with the shared editor's selection/inspector state. It is
not a second canvas and does not resize the Restaurant area or floor. Rotation,
node resize, image calibration and camera/world mapping remain separate
operations. The crop overlay is pointer/touch driven; provide inspector fields
or keyboard-accessible alternatives where required by the host's accessibility
policy.


## Image calibration and precision transforms (M14i)

The package exports `LayoutImageCalibrationInspector` for the two-point
reference measurement and `LayoutImagePhysicalSizeInspector` for precise
width/height entry in millimetres. The image inspector also provides a
high-precision rotation field alongside its slider. These are callback-driven
controls; hosts must apply a submitted physical size to the selected node
geometry as one atomic editor/history update.

Calibration is stored with the image placement and is based on normalized
coordinates in the original immutable source asset version plus trusted source
pixel dimensions. It is not derived from canvas zoom, crop display size or
Restaurant floor scale. The host owns exact-version source dimension inspection,
calibration validity when assets change, selected-node geometry mapping,
persistence and undo grouping. No control here mutates the Restaurant area or
floor dimensions.


## Visual image calibration editor (M14j)

LayoutImageCalibrationEditor provides a direct-manipulation A/B marker overlay and measurement line for the complete, uncropped source rendition. Marker positions remain normalized to source pixels. It emits transient preview values while dragging and one committed calibration at gesture end; the host owns exact asset-version validation and the atomic document/history operation. Reuse the existing host-resolved image preview pipeline. Do not calibrate against a crop-only preview or alter Restaurant floor scale.

## Calibrated physical image sizing (M14k)

`LayoutImagePhysicalSizeInspector` supports optional calibrated sizing and
aspect-ratio locking. With a calibration, the locked ratio comes from the
trusted source pixel dimensions; without one, it preserves the current physical
width/height ratio. The "Use calibrated source size" action emits the physical
dimensions of the complete source rendition. Each callback is one completed
edit; the host owns the selected-node geometry/history transaction and exact
asset-version validation.

## Shared rotation handle (M14l)

`LayoutRotationHandle` is a host-positioned control for the existing shared
selection overlay. Position it above the selected bounds and provide the
selection center in global screen coordinates. It calculates center-relative
pointer angles, normalizes them to [0, 360), and supports configurable angular
snap increments and thresholds.

Pointer movement emits transient preview values; pointer-up emits one commit.
The handle also exposes semantic increase/decrease actions (1 degree by
default) for accessible switch/keyboard interaction. The host maps the committed
angle to the selected node or extension-owned transform properties and creates
one document/history operation. The widget does not mutate LayoutDocument or
change the canonical document codec. Preserve image crop, calibration, asset
version and other presentation fields when applying image rotation.

## Canvas-integrated rotation (M14m)

When the host supplies `onRotationCommitted`, the canvas adds a rotation
handle to its existing selection overlay. The handle is hit-tested and routed
through the canvas's existing scale gesture recognizer, so rotation does not
compete with a nested gesture detector. Rotation is calculated around the
selected bounds center. Multi-selection uses the same affordance.

`onRotationPreviewChanged` receives transient `LayoutRotationChange`
payloads; `onRotationCommitted` receives one final payload on pointer-up.
The payload includes selected editor IDs, base document revision, start/end
angles and the shortest signed delta. Semantic increase/decrease actions
provide 1-degree precision commits. The host owns revision validation,
extension-specific property updates and the single history transaction.
Without a commit callback, the rotation affordance is not shown.

The canvas does not persist rotation or mutate extension properties itself.
The host must define mixed-angle multi-selection behavior and preserve
unrelated image placement fields such as crop, calibration and asset version.

## Generic transform persistence (M14n)

The shared core now persists a generic node rotation and normalized pivot in
`LayoutNode.transform`; position and size remain in `LayoutNode.geometry`.
The canvas renders this transform and inverse-transforms pointer hit testing so
rotated nodes remain selectable. Rotation previews are rendered without
mutating the source document.

Hosts apply a completed `LayoutRotationChange` by constructing one
`LayoutDocument.transformNodes` patch map and committing it through
`LayoutDocumentHistory.commitTransforms`. This creates one atomic undo step
for the selected set. The host validates the callback's base revision and
selected IDs before committing. Preserve extension-owned image placement
properties and immutable asset references.

## Rotation-aware selection and group operations (M14o)

Selection bounds now enclose the rotated visual corners of every selected
node. A single rotated node receives a rotated outline and corner handles;
multi-selection retains an axis-aligned group frame around all visual bounds.
Single-node resize hit testing follows the rotated corners and converts pointer
deltas into node-local axes. Group resize, alignment, distribution and smart
alignment snapping use visual bounds while preserving each node's rotation.

The host can apply a completed `LayoutRotationChange` using
`LayoutDocumentHistory.commitRotation(nodeIds, deltaDegrees)`. This rotates
all selected nodes around one shared visual-bounds center and commits one
undoable document operation. Supply an explicit world pivot when a different
group anchor is required.


## Extension-owned pointer gestures

`LayoutEditorCanvas` exposes optional custom gesture capture callbacks for
extensions that need finer-grained interaction inside a selected node.
Extensions may claim a pointer at gesture start, receive world-space updates,
and finish or cancel one operation. If the extension declines capture, normal
canvas node selection, movement, resize, pan and zoom remain unchanged.

Keep the shared canvas as the only pointer router and gesture arena. Extension
overlays should be paint-only and ignore pointer input. A multi-pointer pinch
cancels an active custom gesture before zooming.

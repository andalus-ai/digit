# Alhambra Layout Asset Shape Editor

Optional Flutter integration between the reusable vector shape catalog and the
shared LayoutEditorCanvas.

## Usage

Construct this extension from a tenant/document-authorized
LayoutShapeCatalogSnapshot, add its renderer to the editor registry, and use
paletteItems to populate the host's shape palette. A palette item creates a
canonical LayoutNode with kind alhambra.shape.asset and properties
shapeAssetId plus shapeVersion.

The node references an exact immutable asset version. It does not copy path
commands into the layout document, and it does not create a Restaurant table,
seat or other domain entity. Hosts remain responsible for persistence,
authorization, asset lifecycle and migration behavior.

## Rendering

- Paints normalized path commands directly through Flutter Path/Canvas.
- Supports move, line, quadratic, cubic and close operations.
- Resolves composite parts by exact asset ID/version and applies normalized
  placement and rotation.
- Uses the shared LayoutComponentRegistry; no global renderer registration.
- Shows a visible placeholder when a referenced exact version is not present
  in the supplied catalog.

## Editing

- `LayoutShapePathEditing` creates validated immutable path-definition drafts by moving anchors/control points or replacing a command. Coordinates remain normalized to 0..1.
- `LayoutShapeInspector` exposes per-placement fill, stroke, stroke width and rotation through callback-driven node updates.
- Inspector presentation properties belong to the placement node. They do not mutate shared source assets.
- Publishing changed path geometry must create a new immutable asset version; never overwrite a version referenced by existing layouts.

The host commits inspector callbacks through its document/history boundary and owns durable persistence, authorization, asset versioning, audit and conflict handling. Restaurant retains physical layout validation and domain semantics.

## Pointer-driven path editing

Embed `LayoutShapePathEditor` for anchor and curve control-point manipulation.
It renders visible handles and control guides, supports optional normalized
grid snapping, and emits transient drafts during drag plus one completion
callback. The host should commit only the completed definition as one undo
step and publish it as a new immutable asset version.

## Boundaries

This is an interactive-editor renderer adapter, not a storage resolver, asset
browser, import pipeline or physical-layout validator. It does not add a
second gesture engine, node geometry model or shape codec. The host should
rebuild the authorized catalog and editor registry when asset availability
changes. Restaurant owns physical clearance, capacity and table/seat semantics.


## Composite shape editing (M32)

Use `LayoutCompositeShapeEditing` for immutable part-level transforms,
add/remove/duplicate/reorder, edge alignment and equal-gap distribution.
Every edit preserves the child part's exact asset ID and version. Operations
validate normalized bounds and reject invalid edits rather than silently
clamping or changing the referenced asset.

Embed `LayoutCompositeShapeInspector` for part selection and transform
controls. It resolves labels only from the supplied catalog snapshot and
shows a missing-version state when an exact child reference is unavailable.
Slider movement emits transient candidates; the completion callback is the
host's history-commit boundary. Toolbar operations emit one candidate and one
completion callback.

The host owns composite asset version allocation, persistence, authorization,
undo/redo, audit and conflict handling. Publishing a changed composite must
create a new immutable version. Existing published layouts and composites
continue to resolve their exact pinned child versions.


## Shared-canvas composite part interaction (M33)

Create a `LayoutCompositePartCanvasInteraction` from an authorized catalog
snapshot and connect its `start`, `update`, `finish` and `cancel` methods
to the corresponding custom gesture callbacks on `LayoutEditorCanvas`.
The adapter captures pointer gestures only when the pointer hits a part in the
currently selected composite node; other pointer gestures remain owned by the
shared canvas (node move/resize, pan and pinch zoom).

The interaction supports part move, four-corner resize and rotation. It maps
screen input through the shared viewport and node transform into normalized
composite coordinates, performs part-local hit testing, and preserves exact
child asset-version references. Optional normalized grid snapping is
configurable through `snapDivisions`.

Stack `LayoutCompositePartHandleOverlay` above the shared canvas using the
same node geometry, viewport scale/translation and node transform. It paints
the selected part outline, corner handles and rotation handle while ignoring
pointer input; the shared canvas remains the only gesture arena and pointer
router. The host supplies the currently previewed definition and selected
part index to keep handles synchronized with transient drafts.

The interaction emits immutable preview definitions and one final committed
definition. The host remains responsible for applying the composite asset
version change, persistence, undo/redo, authorization and audit. A pinch zoom
cancels an active part gesture before the canvas zoom takes over.


## Composite part workflow (M34)

`LayoutCompositePartSelection` uses stable `partId` values and survives immutable definition replacement and draw-order changes within the same composite asset ID/version. Selection is invalidated when the owning composite version changes or a selected part is removed.

`LayoutCompositePartWorkflow` provides immutable multi-part move, copy, paste and delete operations. The in-memory clipboard preserves exact child asset ID/version references and contains no binary bytes or authorization claims. Paste validates normalized bounds and fails rather than clipping or silently substituting asset versions.

`LayoutCompositePartKeyboard` maps platform-neutral key intent to nudge and rotation operations. Hosts own focus, physical-key mapping, modifier handling, accessible toolbar equivalents, snapping policy, and history. Fine movement uses a reduced increment; all commands return a candidate definition and must be committed once through the host's existing immutable-version and undo boundary.


Embed `LayoutCompositePartHierarchy` beside the shared canvas to provide accessible multi-part selection. It reports stable part IDs and displays an unavailable-version state when a child reference cannot be resolved from the supplied catalog.


## Stable composite part identity (M35)

Every persisted composite part now has a stable `partId`. Shape asset schema
v2 writes that ID alongside the version-pinned child reference. The decoder
continues to accept schema v1 and deterministically migrates each old part to
`legacy:<compositeAssetId>@<compositeVersion>:<originalIndex>`. Re-encoding
writes schema v2; subsequent reorder and edits preserve the assigned IDs.

Newly authored composites should assign host-generated globally unique IDs
(UUID/ULID or an equivalent collision-resistant identifier) before publication.
`withStablePartIds` is the explicit normalization boundary; its deterministic
fallback is intended for legacy migration/local compatibility, not as a
distributed ID generator.

Selection and the hierarchy now use part IDs, so reorder does not change which
part is selected. The inspector and shared-canvas interaction expose selected
part IDs while retaining index callbacks for compatibility. All geometry
operations and direct manipulation must preserve part IDs. Clipboard paste and
duplicate require caller-supplied fresh part IDs. Generate UUID/ULID-style IDs
in the host before invoking these APIs; never rely on positional or
codec-generated IDs for newly authored parts.

Part IDs are scoped to one immutable composite asset version. They are not
domain entity IDs, child asset IDs, or authorization identifiers.


## Composite edit transactions and version lineage (M36)

Use `LayoutCompositeEditSession` when editing a published composite. Open it
with the immutable source definition and a host-provided optimistic revision.
Call `update` with validated immutable candidate definitions for transient
preview; each candidate must retain the original asset reference and stable
part IDs. The source definition is never mutated.

Commit once, after the host confirms the current asset reference and revision
still match the session base. Supply the immediate next version reference
allocated by the host. The result contains the new immutable definition and a
single-parent `LayoutCompositeVersionLineage` edge. A stale asset version or
revision raises `LayoutCompositeEditConflict`; reload and explicitly rebase
rather than silently applying a stale draft. `cancel` discards the draft.

The session is in-memory coordination, not durable history or a publication
service. Hosts continue to use `LayoutLibraryAsset.addVersion` and their
existing persistence transaction for immutable version storage. Hosts own
revision allocation, authorization, tenant scope, ID generation, catalog
validation, audit, durable undo/redo and recovery. Do not write preview frames
to storage or mutate an already-published version.

## Direct composite gesture identity validation (M37)

LayoutCompositePartGesture is a public editing primitive and validates stable
part identity itself, not only when created through the catalog-backed canvas
adapter. Construction rejects missing, blank or duplicate partId values.
Normalize schema-v1 legacy definitions explicitly before creating a gesture;
never let a direct gesture path edit an unnormalized definition.
Existing IDs are preserved by move, resize and rotation. The host supplies
fresh IDs for newly authored parts through the existing workflow APIs.

## Draft recovery and atomic publication (M37)

Use `LayoutCompositeDraftCheckpoint.capture` to create a portable JSON
checkpoint containing both the immutable transaction base and the current
candidate, the exact base asset reference, optimistic host revision and a UTC
creation timestamp. Store checkpoints through the host's authorized draft
storage; the package never writes files or assumes a tenant/workspace identity.
Decode and call `restoreSession` to resume editing. A restored draft is not
automatically current: publication must re-check the original asset reference
and host revision. The host owns checkpoint retention, encryption, access
control, recovery UX and cleanup.

Before publication, call `LayoutCompositePublication.prepare` with the current
authorized `LayoutShapeCatalogSnapshot`, source reference/revision and
host-allocated next version. It validates a prospective catalog containing the
new immutable composite version, including exact child-version availability,
dependency cycles and configured resource limits. Invalid catalog state or
stale source leaves the edit session open so the host can correct or discard
the draft.

The returned `LayoutCompositePublicationPlan` is a validated candidate, not a
database transaction. M39 adds an explicit prepared phase: the plan locks the
in-memory edit session while the host performs its transaction. The host must
atomically re-check the expected source reference and revision, append metadata
using the existing `LayoutLibraryAsset.addVersion`, persist the immutable
shape payload, and publish the new catalog/version pointer. Call
`plan.complete()` only after that durable transaction succeeds. If it fails,
call `plan.abort()` to release the unchanged draft for retry. Never mark the
session committed before durable publication. Hosts must serialize competing
publications and use idempotency keys for retries. Keep old pinned versions
available while referenced by layouts or composites.


## Durable publication completion boundary (M39)

`LayoutCompositePublication.prepare` now moves the edit session into
`prepared`, locking its candidate against further edits while the host
persists the plan. The plan exposes the exact immutable commit and prospective
catalog to the host transaction.

- On successful durable publication, call `plan.complete()` to mark the
  in-memory session committed.
- If the host transaction fails or is rolled back, call `plan.abort()` to
  return the same unchanged draft to `open` for an explicit retry.
- A prepared session cannot be updated, cancelled, or completed twice.
- The convenience `session.commit` remains for purely in-memory callers;
  durable hosts should use prepare/complete around their own transaction.

This is a lifecycle coordination contract, not a database transaction manager.
The host still owns atomic storage of metadata, payload and catalog pointer,
optimistic concurrency, authorization, idempotency and crash recovery. A host
must reconcile a process crash after database commit but before
`plan.complete()` by reloading authoritative persisted state; it must not
blindly replay the old plan.

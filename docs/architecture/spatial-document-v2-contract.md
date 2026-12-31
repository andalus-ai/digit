# Spatial Document v2 — Volumetric Model and Migration Contract

## Status

Architecture contract with an initial Core model/codec implementation in MP3b. Full editing, Studio migration and volumetric authoring are not yet implemented.

## Why this decision is needed

The current Core document is deliberately planar:

- `DigitNode.geometry` is a 2D rectangle.
- `DigitTransform` stores a 2D rotation angle and normalized pivot.
- `groupId` is a flat editor grouping key, not containment.
- `DigitDocumentHistory` commits immutable document snapshots.
- Canonical `alhambra.layout.document` schema v1 serializes this planar model.

Studio separately retains `parentId`, status, domain preset and unknown legacy fields in its paired sidecar. The existing `parentId` is a containment relationship (for example, chair/table or bay/rack), but it is not currently transform parenting in the 3D renderer. The sidecar and Core document are committed together by the Studio session.

Adding a 3D translation directly beside the current rectangle would create competing X/Y position sources. Adding a Core `parentId` without a migration contract would also create two competing hierarchy owners. MP3 must solve both problems as one versioned model evolution.

## Decisions

### 1. Preserve the planar v1 contract

- Do not change the meaning or defaults of `DigitRect`, `DigitTransform`, or canonical schema v1.
- Existing v1 documents remain planar and decode exactly as before.
- Do not infer height, thickness, elevation, floor membership or physical units from a 2D rectangle, list order, labels, domain presets or illustrative isometric extrusion.
- Existing `Layout*` typedefs and import paths remain source-compatible.

### 2. Introduce an explicit spatial node model in schema v2

Schema v2 must use one authoritative spatial geometry representation per node. It must not persist both a 2D rectangle and an independent 3D translation/scale that can disagree.

The v2 spatial geometry contract must explicitly represent:

- A local-space origin/placement.
- Plan footprint dimensions (width and depth).
- Optional authored vertical extent (height); absence means unknown/not authored, not zero physical clearance.
- A local transform with translation, rotation and scale in the declared coordinate frame.
- A stable optional parent reference.
- A geometry/model capability discriminator so planar-only nodes remain valid without pretending to be volumetric.

The implementation may expose ergonomic value types, but there must be one serialized source of truth. A v1 node migrates to a planar v2 node with its existing X/Y footprint, identity rotation/scale, root parent and no authored height. Migration must not manufacture a physical height.

### 3. Promote generic containment only through an explicit migration

The long-term spatial document owns generic stable-ID hierarchy because containment is shared by restaurants, warehouses, factories, parking and campuses. However:

- Do not reinterpret `groupId` as `parentId`.
- Keep Studio's current sidecar as the compatibility source while v1 documents are in use.
- Add a deterministic, explicit v1 Studio migration that copies each valid sidecar `parentId` into v2 exactly once.
- Preserve unknown sidecar fields and operational status outside the design-time spatial model.
- Reject missing parents, self-parenting and cycles before activation.
- Keep parent hierarchy distinct from level membership. Levels continue to have explicit descriptors/elevations and stable membership mappings; never infer floors from containment.

### 4. Define transform mathematics before editing

Use a right-handed Digit world frame: X east/right, Y north/forward, Z up. Units belong to an explicit document/site coordinate-frame declaration; Core must not assume metres globally.

The required composition convention is:

`worldMatrix(node) = worldMatrix(parent) × localMatrix(node)`

Within a local TRS matrix, apply scale, then rotation, then translation to a point (column-vector convention). Quaternion composition is parent rotation multiplied by local rotation. Document the exact matrix storage order and vector convention in the public API and fixtures.

A non-uniformly scaled parent combined with rotated children can produce shear in the composed world matrix. A pure TRS local representation cannot always preserve arbitrary world transforms during reparenting. Therefore:

- Normal authoring stores validated TRS values.
- Preserve-world reparenting must decompose the resulting matrix and verify it is representable as TRS within a documented numeric tolerance.
- If shear or a singular parent matrix makes the result unrepresentable, reject the whole operation without changing the document.
- Never silently discard shear, normalize a zero quaternion into an arbitrary orientation, or accept non-finite values.
- Quaternion values must be finite, non-zero and normalized at the API boundary; serialized canonical values use a deterministic sign convention to avoid equivalent `q`/`-q` churn.
- Scale policy must explicitly reject zero components for invertible transforms; negative scale/reflection support must be either fully tested or rejected in the first release.

### 5. Reparenting and hierarchy operations are atomic

Provide explicit preserve-local and preserve-world reparent modes. A batch reparent validates the final graph, not intermediate map iteration order.

Define these behaviors:

- Reparent preserves local transform only when explicitly requested.
- Preserve-world computes the new local transform from the inverse new-parent world matrix and rejects unrepresentable results.
- Removing a parent uses an explicit cascade policy; no dangling children are allowed.
- Duplicating a selected hierarchy duplicates the complete selected subtree, remaps internal parent IDs, and clears domain-entity bindings by default.
- Duplicating a child without its parent makes it a root unless the caller explicitly supplies a new parent.
- Reordering visual/layer presentation does not change hierarchy or transforms.
- Flat visual groups remain independent of hierarchy.

Each operation produces one immutable document revision and one paired Studio history entry. Undo/redo restores Core and Studio sidecar state atomically during the compatibility period.

### 6. Keep renderer and runtime state outside Core

Core owns geometry, coordinate frames, hierarchy, transforms, validation and serialization. Optional visualization packages own cameras, scene graph nodes, GPU resources, picking implementation and renderer-specific matrices. Hosts own authorization, persistence, tenancy, operational status, telemetry, freshness and durable concurrency.

A 2D-only application must not resolve or import the optional 3D renderer.

## Migration and compatibility plan

1. Characterize canonical v1 documents and real Studio JSON fixtures, including unknown root/element fields and nested `parentId` cases.
2. Add schema v2 decoder/encoder alongside v1 support; do not silently change v1 output.
3. Add a pure migration function with explicit source/target schema versions and structured diagnostics.
4. Preserve the original Studio sidecar during migration; lift only validated hierarchy links into the v2 spatial document.
5. Round-trip v1 → v2 → Studio JSON with unchanged IDs, planar coordinates, rotations, labels, groups, status, domain properties and unknown fields.
6. Require explicit handling for malformed hierarchy. Never auto-repair cycles by choosing an arbitrary parent.
7. Keep the existing adapter and v1 codec until all known consumers have migrated and characterization tests pass.

## Required test matrix

- v1 golden fixtures decode unchanged; v1 encoder output remains byte/structure compatible where currently guaranteed.
- v1-to-v2 migration preserves stable IDs, plan geometry, rotation/pivot and opaque properties.
- Missing/unknown parent, self-parent and multi-node cycle are rejected.
- Deep hierarchy world transforms compose deterministically.
- Quaternion normalization, canonical sign, identity, 90-degree axis rotations and invalid values are tested.
- Parent non-uniform scale plus child rotation demonstrates the shear case.
- Preserve-world reparent succeeds for representable transforms and fails atomically for shear/singular cases.
- Preserve-local reparent keeps the local transform unchanged.
- Batch reparent is order-independent and produces one revision.
- Cascade deletion removes descendants; subtree duplication remaps parent IDs and clears entity bindings.
- Undo/redo restores hierarchy and transforms together with monotonic revisions.
- Studio sidecar unknown fields and runtime status remain lossless and outside Core history.
- 2D-only package graph remains free of Flutter Scene and 3D renderer dependencies.

## Implementation boundary

Do not implement this by adding `parentId` to the current `DigitNode` and a second translation field beside `DigitRect`. First land the contract and fixtures, then implement the new spatial model, codec migration and paired editor commands as one cohesive MP3 implementation milestone.


## Implementation status — MP3a spatial value primitives

The first code slice adds platform-neutral `DigitVector3`, `DigitQuaternion`,
`DigitSpatialTransform` and `DigitSpatialGeometry` values to Core. They
validate finite vectors, normalized/canonical quaternion inputs, positive
non-uniform scale, positive plan footprint dimensions and optional authored
height. Placement has one TRS source; height remains unknown when absent.

This slice deliberately does not attach these values to `DigitNode`, change
canonical schema v1, migrate Studio `parentId`, or claim matrix composition,
hierarchy, reparenting or volumetric editing. Those remain the next cohesive
document/codec/history implementation. The planar Core API is unchanged.


## Implementation status — MP3b Core foundation

The initial Core slice now provides:

- `DigitSpatialCoordinateFrame`: stable frame identity, an explicit unit and
  the fixed right-handed X-east/Y-north/Z-up convention.
- `DigitSpatialNode` and `DigitSpatialDocument`: a separate v2 model with
  one spatial geometry source, stable parent references and independent flat
  visual grouping.
- Geometry capability metadata (`footprint`, `volumetric`, `model`) and
  optional authored height.
- Construction-time validation for duplicate IDs, unknown/self parents and
  hierarchy cycles.
- `DigitMatrix4` and `worldMatrixFor`: row-major affine matrices multiplied
  by column vectors in parent-world × local order. Composed matrices retain
  shear; they are not silently decomposed to TRS.
- A separate `alhambra.layout.spatial-document` schema-v2 codec. Canonical
  layout schema v1 and its codec remain unchanged.
- An explicit in-memory v1-to-v2 migration that requires a caller-supplied
  coordinate frame, preserves IDs/metadata/plan extents and accounts for the
  old normalized rotation pivot in the migrated origin. It adds no height or
  parent relationships.

This is a Core foundation, not completion of MP3b. The next slices must add
focused matrix/migration fixture coverage, atomic hierarchy commands (including
preserve-local and shear-aware preserve-world reparenting), cascade/subtree
operations, Studio sidecar parent lifting, paired session history, and package
boundary checks. Do not expose v2 as the Studio default or claim production
3D editing readiness until those gates pass.


## Implementation status — MP3c atomic reparent operations

The Core spatial document now exposes an immutable batch reparent operation:

- `DigitSpatialReparentMode.preserveLocal` keeps the authored local TRS and changes only parent references.
- `DigitSpatialReparentMode.preserveWorld` retains the previous world affine matrix and computes a new local transform using the inverse of the new parent's world matrix.
- The final parent graph is validated as a whole before a result is returned, so batch input order does not affect validity and no partial mutation can escape.
- `DigitMatrix4.inverse` uses pivoted elimination and rejects singular matrices.
- `DigitMatrix4.toSpatialTransform` accepts only affine matrices representable as positive-scale TRS. It rejects shear, reflections, singular scales and non-affine matrices instead of approximating them.
- The source document remains immutable. The operation returns a new snapshot or throws.

This slice does not yet add cascade deletion, subtree duplication, persisted Studio sidecar lifting, or v2 paired Studio history. Studio's existing session still pairs the planar `LayoutDocument` with its legacy sidecar; do not route v2 operations through that session until a dedicated migration and compatibility design is implemented.


## Implementation status — MP3d deletion and subtree duplication

Core now exposes explicit immutable hierarchy operations:

- `removeNodes` requires `DigitSpatialDeleteMode`. `rejectIfChildren` refuses to orphan surviving nodes; `cascade` removes the complete descendant closure.
- `duplicateSubtrees` duplicates selected hierarchy roots and all descendants, remaps every internal parent reference, and returns a source-to-copy ID map.
- The host injects the ID generator. Core does not generate random IDs or assume a storage identity service.
- A copied root whose original parent is outside the copied set becomes a root unless the caller supplies a destination parent. Selecting both an ancestor and its descendant copies that subtree only once.
- Domain-entity bindings are cleared by default to prevent visual copies from silently claiming the same business entity. Hosts may explicitly opt into preserving them.
- Generated IDs are checked for nonblank values, collisions with existing nodes and collisions within the batch before a result is returned.
- Deletion and duplication are immutable and atomic. Existing source snapshots and planar schema v1 remain unchanged.

This does not yet migrate Studio sidecar containment into v2 or provide paired v2 Studio undo/redo. Those remain prerequisites before enabling v2 persistence or replacing the legacy Studio session.


## Implementation status — MP3e Studio spatial migration and paired history

Studio now has an opt-in migration boundary alongside the unchanged planar
adapter/session:

- `DigitStudioSpatialMigration.fromLegacy` requires an explicit coordinate
  frame and unit, migrates the planar Core document through the Core v1-to-v2
  migration, and lifts legacy `parentId` values into the v2 spatial graph.
- The complete v2 graph is validated before a migration result is returned.
  Missing parents, self-parenting and cycles are rejected; no hierarchy is
  guessed or repaired.
- The versioned Studio sidecar stores root metadata and per-node extension
  fields that are not owned by Core. It does not duplicate spatial hierarchy,
  geometry, locks, visibility, entity bindings or Core properties.
- Operational `status` is extracted into a separate migration result and is
  not stored in the design-time sidecar or paired undo history.
- `DigitStudioSpatialSidecarCodec` versions the non-spatial metadata
  independently and binds it to the spatial document ID.
- `DigitStudioSpatialEditorSession` commits the spatial document and Studio
  sidecar as one immutable snapshot, with one monotonic session revision and
  paired undo/redo.

This is an isolated migration/session API, not a production route switch. The
legacy adapter, legacy JSON shape and current Studio session remain intact.
The host must keep runtime status in its runtime projection and persist the
Core spatial document and Studio sidecar as paired versioned artifacts.


### Spatial v2 persistence boundary

The opt-in Studio v2 persistence path stores a single versioned bundle
containing the canonical Core spatial-document envelope and the versioned
Studio sidecar envelope. It uses the separate `SpatialLayoutRepository`
contract and must not share a legacy v1 record's key space or serialize
through `LayoutSchema`. Save acknowledgements are conditional on the same
session generation and revision still being active after the write completes.
A load fully decodes and validates both envelopes before replacing the active
session. Runtime status is not persisted in the design-time bundle; it remains
a separate runtime-state concern. A production backend adapter and migration
of real legacy fixtures are still required before enabling v2 persistence in
the production route.

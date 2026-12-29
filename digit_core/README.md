# Alhambra Layout Core

Pure-Dart primitives shared by layout-capable modules.

## Scope

The package provides framework-neutral geometry, immutable in-memory layout
editing contracts, local undo/redo snapshots, lossless legacy JSON
compatibility, canonical document persistence, asset metadata and portable
package validation. It has no Flutter, Riverpod, POS, Dashboard, F&B or
Restaurant dependency.

## Geometry and editing

- `LayoutPoint`, `LayoutSize` and `LayoutRect` are immutable values.
- `LayoutDocument` is an immutable ordered collection of `LayoutNode` values.
- Operations return new snapshots; node IDs are stable editor identities.
- `domainEntityId` is a separate optional reference. Duplicating a visual node
  creates a new editor ID and clears the domain reference by default.
- Component kinds and extension properties remain open/opaque to core.
- `LayoutDocumentHistory` provides local snapshot undo/redo, not durable audit,
  server concurrency control or collaboration.

## Persistence compatibility

`LegacyLayoutCodec` preserves raw legacy layout objects and the known
`kaysir.layout.export` wrapper at schema version 1, including unknown fields.
`LegacyLayoutView` exposes common metadata without changing the raw payload.

`CanonicalLayoutCodec` reads and writes the new
`alhambra.layout.document` schema v1. It round-trips ordered nodes, editor
labels/groups, visibility/locking, geometry, optional domain references and
opaque JSON extension properties. It omits local revision counters, selection,
viewport, gesture drafts and history.

Canonical v1 is a new format; it does not automatically migrate legacy POS
payloads. Hosts must obtain real consumer exports and add migration/round-trip
characterization before switching production persistence.

## Asset metadata and portable packages

`LayoutAssetReference` and `LayoutAssetManifest` define stable asset metadata
using `alhambra.layout.assets` schema v1. References contain an asset ID, open
kind, MIME type, display filename, byte length and optional SHA-256/pixel
dimensions. They never contain bytes, URLs, local paths or storage credentials.

`LayoutPortablePackage` combines a canonical document, asset manifest,
explicit node-to-asset usage index and binary payloads keyed by stable asset ID.
Its JSON index is separate from binary bytes, so hosts can wrap it in ZIP,
streaming or platform-specific containers. The core package validates identity,
exact manifest/byte membership, known node/asset references, duplicate usages,
unreferenced assets, byte lengths and optional SHA-256 digests.

The host supplies the SHA-256 function to `validateIntegrity`; core does not
select a crypto package or use platform APIs. The usage index is explicit:
core does not inspect extension-owned node properties or assume a universal
`assetId` convention.

This milestone is an in-memory package/index contract, not a ZIP archive or
file-picker implementation. Import staging must validate the package before
the host performs any durable activation.

## Host responsibilities

Hosts own upload/download, MIME sniffing, malware scanning, file limits,
tenant/user authorization, storage, signed URLs, offline cache, retries,
retention, garbage collection, archive/container I/O and atomic activation.
Never put credentials, signed URLs or absolute paths in layout core.

Hosts must verify uploaded bytes, MIME sniffing, limits, hashes, authorization, tenant scope, storage, offline cache and lifecycle. Node/extension properties may refer to stable asset IDs; hosts validate those IDs against the manifest. Portable package/container and binary import/export are described below.

## Reusable asset metadata (M14a)

The pure-Dart asset contract is shared by layout-capable domains:

- `LayoutAssetReference` identifies an immutable asset version without
  embedding storage URLs or binary bytes.
- `LayoutAssetMetadata` records kind, MIME type, byte length, SHA-256,
  optional intrinsic dimensions, owner scope, license, provenance and variants.
- `LayoutAssetMetadataCodec` provides strict JSON encode/decode and rejects
  unknown enum values or invalid identity/integrity metadata.

System assets have no owner ID; workspace and personal assets require one.
Hosts must derive the trusted owner scope from authenticated context rather
than accepting it as authorization from an imported document. The metadata
codec is not an upload validator, malware scanner, storage adapter or access
control boundary. A host asset repository must verify bytes against SHA-256,
inspect actual file signatures, enforce quotas and resolve references under
trusted scope.


## Reusable vector shape definitions (M14b)

- `LayoutShapeDefinition` stores versioned normalized vector paths using
  platform-neutral move, line, quadratic, cubic and close commands.
- `LayoutCompositeShapeDefinition` composes versioned shape references using
  normalized placement rectangles and rotation.
- Coordinates are normalized to 0..1; rendering and physical sizing belong to
  the consuming editor/domain adapter. No Flutter `Path`, SVG parser or
  storage implementation is included.
- Validate definitions at import/catalog boundaries. Hosts still own asset
  registration, persistence, authorization and resolution.

## Image/vector import policy and previews (M14c)

The shared LayoutAssetImportPolicy evaluates trusted inspection results for
PNG, JPEG, WebP and sanitized SVG. Configurable limits bound file bytes, raster
dimensions/pixels and SVG bytes. MIME values must come from signature/content
inspection, never directly from a client declaration.

The policy is not a decoder or security boundary. Hosts must perform safe
decoding, signature/hash verification, SVG parsing and sanitization, scanning,
authorization, quotas and storage. SVG must have no active content or external
references. LayoutAssetPreviewSpec defines bounded thumbnail and editor
preview renditions; generated previews become separately hashed immutable
asset variants. No binary data, storage URL or asynchronous asset loading is
added to the core/editor in this milestone.

## Portable export/import package (M20)

`LayoutPortablePackage` combines a canonical document, asset manifest,
explicit node-to-asset usage index and binary payloads keyed by stable asset ID.
Its JSON index uses `alhambra.layout.package` schema v1; binary bytes are
separate from the JSON index.

The package validates document/manifest identity, exact manifest/binary
membership, known node and asset references, duplicate usages, unreferenced
assets, byte lengths and optional SHA-256 digests. The host supplies the
SHA-256 function; core does not select a crypto package or use platform APIs.

Asset usage is explicit. Core does not inspect extension-owned node properties
or assume a universal `assetId` convention. Hosts/extensions provide the usage
index and validate their own property conventions.

This is an in-memory package/index contract, not a ZIP archive implementation.
Hosts own container I/O, streaming, malware scanning, MIME sniffing,
authorization, tenant scope, offline caching, retention, garbage collection
and atomic activation. No existing consumer is migrated.


## Image placement and canvas backgrounds (M14e)

`LayoutImagePlacement` stores an immutable asset ID/version, fit mode,
normalized source crop, opacity, rotation, flips and export inclusion. Node
geometry remains in `LayoutNode.geometry`. `LayoutCanvasBackground` supports
solid ARGB color, linear gradients, grid/dot/diagonal patterns and image
backgrounds. `LayoutImagePresentationCodec` validates and round-trips these
contracts without Flutter dependencies.

These are extension-owned presentation contracts, not a migration of
canonical document schema v1. Hosts must validate asset references against the
manifest and provide explicit package usage entries. The canvas painter remains
synchronous; asset resolution and decoded-image lifecycle belong to host/editor
adapters. No bytes, URLs, paths, ImageProvider or ui.Image are persisted.


## Image physical-scale calibration (M14i)

`LayoutImageCalibration` records two normalized endpoints on the original
source image, their known separation in millimetres, and the trusted pixel
dimensions for that exact asset rendition. It derives millimetres per source
pixel and converts between pixel distances and physical millimetres. The
optional calibration is stored inside `LayoutImagePlacement`; older placement
JSON without the calibration key continues to decode unchanged.

Calibration coordinates are source-image coordinates, not crop-window,
viewport, node-bound or Restaurant floor coordinates. Hosts must invalidate or
recalibrate when the immutable asset version or its inspected source rendition
changes. Pixel dimensions must come from trusted host-side inspection, never
user-supplied filenames or metadata.

## Calibrated image physical sizing (M14k)

`LayoutImageCalibration.physicalDimensions` derives the complete source
rendition's physical width and height from trusted source pixel dimensions and
the two-point mm/pixel calibration. It deliberately excludes crop: cropping
changes visible content, not the physical dimensions of the original source.
The returned `LayoutImagePhysicalDimensions` is a computed value, not a second
persisted calibration or document field.

## Generic node transforms and atomic history (M14n)

`LayoutNode.transform` stores a domain-neutral rotation angle and normalized
pivot. Position and size remain canonical in `LayoutNode.geometry`, avoiding
two competing sources of truth. The transform value is immutable and validated
when a node is constructed.

`LayoutDocument.transformNodes` applies geometry and transform patches to
multiple nodes in one immutable revision. `LayoutDocumentHistory.commitTransforms`
records that result as one undo step; undo and redo restore all selected nodes
together while keeping local revisions monotonic.

Canonical document schema v1 accepts an optional node `transform` object.
Default transforms are omitted during encoding, and older v1 documents without
the field decode to zero rotation and a centered pivot. Non-finite angles and
out-of-range normalized pivots are rejected. This is an additive v1 extension;
hosts must still verify their own storage compatibility and preserve
extension-owned image placement metadata in `properties`.

The core transform is presentation geometry only. It does not represent
Restaurant floor scale, physical image calibration, business entity state or
3D transforms.

## Rotation-aware visual geometry and group rotation (M14o)

Each `LayoutNode` exposes `transformedCorners` and `visualBounds`, derived
from its rectangle, rotation and normalized local pivot. These are computed
world-space values; canonical geometry remains the unrotated local rectangle.

`LayoutDocument.rotateNodes` rotates a selected set around a shared world
pivot (by default, the center of the selection's visual bounds). Each node's
own local pivot is preserved: its pivot position orbits the shared pivot and
its rotation receives the same delta. The complete operation creates one
document revision. `LayoutDocumentHistory.commitRotation` makes it one
undo/redo entry.

Consumers should use visual bounds for selection framing, alignment,
distribution, snapping and group resize. Use the unrotated `geometry` only
for local shape dimensions and operations explicitly defined in node-local
axes. Rotation remains 2D presentation state; this does not define 3D or
Restaurant physical-clearance semantics.

## Canonical Digit API names

New Core declarations use `Digit*` names (for example `DigitPoint`, `DigitRect`, `DigitDocument`, `DigitTransform`, `DigitAssetManifest` and `DigitPortablePackage`). Existing `Layout*` names remain typedef aliases for source compatibility. Prefer the canonical names in new integrations.

Asset identity and version pins are separate contracts: `DigitAssetReference` identifies a packaged asset by its stable manifest metadata, while `DigitAssetVersionReference` identifies a versioned asset record used by shape/image metadata. Use the matching contract rather than treating these as interchangeable.


## Multi-level view contracts

Use `DigitLevelDescriptor` to describe a host-owned level to any renderer.
It contains a stable ID, label, plan-space bounds and absolute world-space
finished-floor elevation. Bounds and elevation use the same unit as the host's
plan coordinates; Core does not infer a unit conversion.

Use `DigitLevelVisibility` to apply one visibility policy across plan,
isometric and optional 3D views. A null visible-ID set shows all declared
levels, an empty set hides all level-scoped nodes, and unscoped nodes remain
visible. The set is immutable after construction and can be validated against
the declared descriptors.

Both values are transient presentation contracts, not persisted document
entities. Do not infer levels from parent/child containment or display order,
and do not serialize camera, viewport or level-visibility state into the
canonical document.


## Spatial value primitives (MP3 foundation)

The Core API now exposes renderer-neutral 3D value types:

- `DigitVector3` validates finite X/Y/Z components in the Digit east/north/up
  coordinate convention.
- `DigitQuaternion` provides normalization and a deterministic sign
  representation for equivalent rotations. Validated transform inputs must
  already be normalized and canonical.
- `DigitSpatialTransform` represents local translation, quaternion rotation
  and positive non-uniform scale. Zero and negative scale are rejected in
  this first contract.
- `DigitSpatialGeometry` stores one plan footprint (width/depth), optional
  authored height and one local transform. A missing height means unknown or
  not authored; it does not mean zero physical clearance.

These are value primitives only. They are not attached to `DigitNode`, are
not encoded by canonical schema v1 and do not yet provide hierarchy, matrix
composition, preserve-world reparenting or volumetric editing. Those operations
must arrive with the versioned spatial document and migration contract. The
existing planar document and `DigitTransform` remain unchanged.

## Versioned spatial document v2 (MP3b foundation)

`DigitSpatialDocument` is a separate Core model from the existing planar
`DigitDocument`. It requires an explicit `DigitSpatialCoordinateFrame` with a stable
frame ID, declared linear unit and the Digit right-handed X-east/Y-north/Z-up
axis convention. Core does not silently assume metres.

`DigitSpatialNode` owns a single `DigitSpatialGeometry` value and an optional stable
`parentId`. Flat `groupId` remains a separate visual grouping concept.
Geometry carries a footprint, optional authored height, a geometry capability
(`footprint`, `volumetric` or `model`), and one local TRS transform.
An absent height remains unknown.

`DigitSpatialDocumentCodec` reads/writes the separate
`alhambra.layout.spatial-document` schema v2 envelope; it does not alter
`CanonicalLayoutCodec` or canonical layout schema v1. The explicit
`migrateDigitDocumentV1ToSpatialV2` function maps planar geometry and
accounts for the existing normalized 2D pivot in the migrated origin. The
caller must supply the target coordinate frame and unit; migration invents
neither physical height nor hierarchy.

Hierarchy references and cycles are validated at document construction.
`worldMatrixFor` composes row-major affine matrices using column vectors
(`parentWorld * local`), preserving shear in the matrix result rather than
silently forcing it back into TRS. This is the Core model/codec foundation,
not yet the complete editing milestone: atomic reparenting, subtree operations,
Studio sidecar lifting and paired spatial undo/redo remain follow-up work.


### Spatial hierarchy operations

`DigitSpatialDocument.reparentNodes` applies parent changes atomically. Choose `DigitSpatialReparentMode.preserveLocal` to retain local TRS, or `preserveWorld` to retain the previous world matrix. Preserve-world reparenting requires an invertible new-parent world matrix and a resulting local matrix representable as positive-scale TRS; shear, reflection and singular transforms are rejected. The v1 planar document and Studio's current paired session are not implicitly migrated by these APIs.


## Spatial document v2 hierarchy operations

The separate `DigitSpatialDocument` model supports atomic hierarchy edits:

- `reparentNodes` offers explicit preserve-local and shear-aware preserve-world modes.
- `removeNodes` requires a deletion policy: reject surviving children or cascade through all descendants.
- `duplicateSubtrees` accepts a caller-provided stable-ID generator, remaps internal parent references, and clears domain-entity bindings by default. A selected node whose parent is outside the copied subtree becomes a root unless a destination parent is supplied.
- These operations return immutable snapshots. They do not change canonical planar schema v1 or switch Studio's legacy paired session to v2.

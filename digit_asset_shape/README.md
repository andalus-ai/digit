# Alhambra Layout Asset Shape

Optional pure-Dart custom shape asset package. It reuses
`LayoutShapeDefinition`, `LayoutCompositeShapeDefinition` and normalized
path commands from `alhambra_digit_core`; it does not create a parallel
geometry model.

## Included capabilities

- Versioned JSON codec: `alhambra.layout.shape` schema v2; decodes v1 with deterministic composite part-ID migration.
- Strict validation of normalized path commands and composite placements.
- Immutable catalog snapshots with exact version-pinned references and required stable part IDs for every published composite.
- Composite dependency validation, missing-reference detection, cycle
  detection and bounded dependency depth.
- M24 processing adapter that validates and canonicalizes a shape definition
  into an immutable custom-shape rendition.

## Boundaries

This package validates and normalizes shape data; it does not render Flutter
Paths, raster previews, edit shapes or persist catalog records. Hosts own
authorized source reads, tenant-scoped catalog storage, rendition publication,
hashing, search and audit. Preview rendering is a separate optional adapter.


## Composite part identity (M35)

Composite parts have stable `partId` values. Schema v2 requires unique,
nonblank IDs; schema v1 remains readable and is migrated deterministically
from the owning composite asset ID/version and original serialized part index.
The codec always writes v2. Hosts should assign UUID/ULID-style IDs when
authoring new parts and normalize in-memory legacy definitions before
publishing them into a catalog. The deterministic legacy fallback is not a
distributed ID generator.


## Stable part identity enforcement (M36)

Composite schema v2 encoding requires every part to already have a unique,
nonblank `partId`. Schema v1 decoding remains the only automatic legacy-ID
migration path. Encoding and editor transforms do not invent IDs from array
positions. Hosts must explicitly normalize legacy in-memory definitions with
`withStablePartIds`, supplying an appropriate ID factory, before editing or
encoding them. Newly authored parts must receive host-generated IDs.

## Published catalog identity gate (M38)

A published composite catalog snapshot rejects missing, blank and duplicate
part IDs before dependency traversal. This is stricter than checking only for
null IDs: stable identity must be unique within each owning composite. Normalize
legacy schema-v1 definitions explicitly before constructing the published
catalog snapshot. Child asset references remain exact asset/version pins and
must resolve within the same supplied catalog snapshot.

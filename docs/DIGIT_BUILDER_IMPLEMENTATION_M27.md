# Layout Builder M27 — Custom shape catalog validation

## Package boundary

Add optional pure-Dart package `modules/tools/digit_asset_shape`
(`alhambra_digit_asset_shape`). It reuses the existing core
`LayoutShapeDefinition`, `LayoutCompositeShapeDefinition`,
`LayoutPathCommand` and normalized geometry. Do not create a second shape
domain model or add Flutter rendering dependencies to core.

## Schema and validation

- Define `alhambra.layout.shape` schema version 1 for path and composite
  shape assets.
- Validate normalized path coordinates, command arity/order, shape identity,
  display name and normalized composite placement.
- Catalog references pin exact asset ID/version pairs.
- Reject duplicate catalog identities, missing referenced versions and
  composite dependency cycles.
- Enforce configurable limits for catalog size, path command count, composite
  parts and dependency depth.
- Canonicalize valid definitions before publishing an immutable rendition.
- A rendition must preserve exact source version and processing profile
  version; it contains canonical JSON metadata, not a Flutter Path or bytes.

## Host responsibilities

Hosts own catalog persistence, tenant/workspace authorization, source-version
resolution, hashing, storage, audit, import/export and atomic rendition
publication. The in-memory catalog snapshot validates a supplied view; it is
not a durable repository or cross-tenant reference resolver.

## Explicit exclusions

M27 does not render previews, rasterize shapes, provide a shape editor, change
Restaurant physical validation or alter layout document persistence. A
subsequent optional preview adapter may render the validated normalized path
commands without moving Flutter types into `digit_core`.

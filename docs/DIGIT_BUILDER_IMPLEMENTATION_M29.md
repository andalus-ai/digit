# Layout Builder M29 — Shape editor integration

## Goal

Connect the versioned M27 shape assets to the M9 shared Flutter editor without
moving shape semantics into the editor foundation.

## Package

Add optional package modules/tools/digit_asset_shape_editor
(alhambra_digit_asset_shape_editor) with dependencies on the existing layout
core, editor and shape contracts.

## Node contract

- Kind: alhambra.shape.asset
- Kind version: 1
- Properties: shapeAssetId and shapeVersion
- The reference pins one immutable shape asset version.
- Shape path commands remain in the asset catalog, not duplicated into each
  layout document.
- Editor node ID remains distinct from the asset ID and any domain entity ID.

## Editor integration

The extension exposes palette items and creates ordinary immutable LayoutNode
values. It contributes a LayoutComponentRenderer to the existing per-editor
LayoutComponentRegistry; it does not modify the shared canvas or create global
registration state.

Path and composite shapes are painted directly through Flutter Path and Canvas.
Composite parts resolve exact version pins and apply normalized placement and
rotation. The M28 raster preview package remains useful for asset-browser
thumbnails; it is not used as the editor's source geometry.

## Ownership

The host resolves an authorized catalog snapshot for the current tenant and
document, persists node references, handles asset-version retention and
migration, and rebuilds the registry when catalog availability changes.
Restaurant owns venue/floor/table/seat semantics and physical validation.
The shared editor owns generic selection, movement, resize and history.

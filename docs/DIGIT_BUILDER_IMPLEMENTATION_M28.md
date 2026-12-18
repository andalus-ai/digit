# Layout Builder M28 — Custom shape preview rendering

## Package boundary

Add optional pure-Dart package `modules/tools/digit_asset_shape_preview`
(`alhambra_digit_asset_shape_preview`). It depends on `digit_core`,
`digit_asset_shape`, `digit_asset_processing` and the Dart `image`
package. It must not add Flutter dependencies to core or shape definitions.

## Rendering behavior

- Render normalized path commands: move, line, quadratic, cubic and close.
- Flatten Bézier curves into bounded line segments.
- Render composite shapes by resolving exact shape asset ID/version references.
- Apply each part's normalized placement rectangle and rotation around its
  center; nested composites are bounded by catalog dependency-depth limits.
- Produce deterministic bounded PNG previews; never upscale or allocate from
  untrusted dimensions beyond the profile's maximum dimension.
- Publish preview bytes and metadata as one immutable M24 rendition.

## Host responsibilities

Hosts supply an authorized source reader, a validated catalog snapshot that
contains the exact root definition and all pinned dependencies, SHA-256,
rendition IDs and atomic rendition publication. Run CPU work off the UI isolate
and cap concurrent jobs. A renderer is a preview adapter, not a persistence,
authorization or physical-layout validation boundary.

## Explicit exclusions

M28 is not the interactive Flutter canvas renderer. It does not implement
fills, text, gradients, arbitrary SVG, selection/gestures or Restaurant
clearance/capacity checks. The shared editor and vertical extensions retain
their own interactive and domain-specific responsibilities.

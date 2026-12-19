# Digit optional 3D visualization

This package is an optional Flutter rendering adapter. It is deliberately not
a dependency of Digit Core, Digit Editor, or the 2D Studio package.

## Current capability

- Renders stable-ID scene boxes as retained 3D cuboid nodes.
- Adapts Digit's right-handed X-east/Y-north/Z-up coordinates to the renderer's
  Y-up convention at this package boundary.
- Provides orbit, pinch/dolly and mouse-wheel zoom camera interaction.
- Exposes semantic node labels and selection callbacks for assistive technology.
- Keeps renderer geometry, materials, camera and cache state out of persisted
  Digit documents.
- Reuses geometry/material instances when a node's dimensions and color do not
  change.

The scene box is a visualization DTO, not a new canonical geometry model.
Hosts must map their existing document entities into it. Do not infer physical
height for a production document: supply an explicit height from authoritative
domain geometry or show a separately labelled preview.

## Requirements and platform setup

The adapter uses Flutter Scene. Current releases require Flutter 3.47.6 or
newer. Native builds must enable Flutter GPU for each platform; web uses its
built-in WebGL2 backend. See the package installation guide for the exact
Android, iOS, macOS, Windows and Linux runner settings:

https://pub.dev/packages/flutter_scene

The dependency is isolated here so a 2D-only Digit consumer does not resolve
Flutter Scene or require Flutter GPU.

## Example

```dart
DigitScene3DView(
  boxes: [
    DigitSceneBox(
      id: 'table-01',
      label: 'Dining table 01',
      centerX: 4,
      centerY: 3,
      elevation: 0,
      width: 1.8,
      depth: 0.9,
      height: 0.75,
    ),
  ],
  onNodeSelected: (id) => selectDigitNode(id),
)
```

## Explicit limitations

This is a visualization-only first adapter. It does not write transforms back
to Digit, does not implement canonical pointer raycast picking, imported asset
streaming, floors/hierarchy, or production resource-budget policies. The
selection callback is currently semantic-accessibility selection, not a claim
of complete pointer picking. These are follow-on MP2 tasks; volumetric editing
remains MP3 and must use the shared editor command/history path.

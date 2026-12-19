# Digit optional 3D visualization

This package is an optional Flutter rendering adapter. It is deliberately not
a dependency of Digit Core, Digit Editor, or the 2D Studio package.

## Current capability

- Renders stable-ID scene boxes as retained 3D cuboid nodes.
- Adapts Digit's right-handed X-east/Y-north/Z-up coordinates to the renderer's
  Y-up convention at this package boundary.
- Provides orbit, pinch/dolly and mouse-wheel zoom camera interaction.
- Exposes semantic node labels and selection callbacks for assistive technology.
- Converts screen taps to camera rays and resolves the nearest scene-box hit to a stable Digit node ID.
- Provides renderer-independent nearest-hit ray picking for axis-aligned scene
  boxes using stable node IDs and deterministic tie-breaking.
- Keeps renderer geometry, materials, camera and cache state out of persisted
  Digit documents.
- Reuses geometry/material instances when a node's dimensions and color do not
  change.

The scene box is a visualization DTO, not a new canonical geometry model.
Hosts must map their existing document entities into it. Do not infer physical
height for a production document: supply an explicit height from authoritative
domain geometry or show a separately labelled preview.

## Ray picking

`DigitScenePicker.pick` accepts a world-space `DigitRay3` in Digit's X-east,
Y-north, Z-up frame and returns the nearest `DigitSceneHit`. Direction vectors
are normalized internally; hits include distance, point and face normal.
Parallel rays, misses, maximum distance, rays starting inside a box and
same-distance stable-ID tie-breaking are covered by unit tests.

This is the geometry intersection stage, not a screen-coordinate event adapter.
The host renderer must convert a pointer position and its active camera into a
world-space ray, then call the picker. The Flutter Scene camera creates the screen-to-world ray; the renderer adapter
converts its Y-up coordinates into Digit's Z-up frame before invoking the
shared picker. A tap selects the nearest intersected box and reports its stable
node ID through `onNodeSelected`. Drag/pinch camera gestures remain separate
from tap selection. Picking currently supports axis-aligned box bounds only. Rotated boxes and imported meshes need explicit
authoritative bounds/transforms before they can be added safely.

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

This is a visualization-only adapter. It does not write transforms back to
Digit, load imported GLB assets, map floors/hierarchy or provide production
resource-budget policies. Ray picking is currently axis-aligned geometry-space
intersection; the current adapter handles tap-to-selection only, while richer
pointer capture/hover and rotated/imported mesh picking remain future work. Volumetric editing remains MP3 and
must use the shared editor command/history path.

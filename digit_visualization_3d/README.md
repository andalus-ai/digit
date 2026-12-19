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


## Imported glTF assets and fallback

Use `DigitSceneAsset` when the host has resolved a stable Digit asset identity
and immutable version to an app-bundle GLB path. The host owns asset resolution,
version pinning and authorization; this package does not fetch arbitrary URLs.

```dart
DigitScene3DView(
  boxes: const [],
  assets: const [
    DigitSceneAsset(
      id: 'oven-01',
      label: 'Kitchen oven',
      assetPath: 'assets/models/oven.glb',
      centerX: 4,
      centerY: 3,
      elevation: 0,
      fallbackWidth: 1.2,
      fallbackDepth: 0.9,
      fallbackHeight: 1.8,
    ),
  ],
)
```

The adapter uses Flutter Scene's declarative `SceneModel` loader. It displays a
simple cuboid while the model loads and if loading fails. Fallback bounds are
required and explicit; they are visualization bounds only, not a replacement
for canonical geometry. Model scale is mapped from Digit X/Y/Z to renderer
X/Z/Y at the coordinate boundary. Node IDs must be unique across box and model
inputs.

For shipped models, run `dart run flutter_scene:init` in the host app and
prefer the package's build-time asset pipeline. Runtime GLB import is useful
for user-supplied/local assets but reparses the model at load time. The host
application must declare model sources in its asset manifest.

Static scenes use Flutter Scene's on-demand render mode and wake for camera
interaction, reducing unnecessary continuous redraw. Verify this behavior on
supported devices before setting production frame or memory budgets.

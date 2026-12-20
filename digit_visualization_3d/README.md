# Digit optional 3D visualization

This package is an optional Flutter rendering adapter. It is deliberately not
a dependency of Digit Core, Digit Editor, or the 2D Studio package.

## Current capability

- Renders stable-ID scene boxes as retained 3D cuboid nodes.
- Adapts Digit's right-handed X-east/Y-north/Z-up coordinates to the renderer's
  Y-up convention at this package boundary.
- Provides orbit, pinch/dolly and mouse-wheel zoom camera interaction.
- Performs pointer raycast picking for primitive boxes and nested imported GLB
  meshes, resolving hits to the owning stable Digit node ID.
- Sends pointer and semantic selection through the same `onNodeSelected`
  callback; the host remains the owner of selection state.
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
  onNodeSelected: (id) => editorSession.selectNode(id),
)
```

The callback is an event boundary, not an internal selection store. Wire it to
the host's existing editor session so selection stays synchronized across 2D,
isometric and 3D views. Switching views must not clear or duplicate selection.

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

Pointer picking raycasts the actual rendered scene. When a GLB mesh is hit,
the adapter walks its scene-graph ancestors until it finds the owning
`SceneModel` node whose name matches a known Digit ID. Renderer-internal glTF
mesh names are never exposed as document IDs. If no known owner is found, the
tap is ignored.

For shipped models, run `dart run flutter_scene:init` in the host app and
prefer the package's build-time asset pipeline. Runtime GLB import is useful
for user-supplied/local assets but reparses the model at load time. The host
application must declare model sources in its asset manifest.

Static scenes use Flutter Scene's on-demand render mode and wake for camera
interaction, reducing unnecessary continuous redraw. Verify this behavior on
supported devices before setting production frame or memory budgets.

## Multi-level scenes

Pass explicit `DigitSceneLevel` descriptors with absolute world-space floor
elevations. Assign each level-scoped `DigitSceneBox` or `DigitSceneAsset` the
matching `levelId`. The adapter validates level identity and renders each
visible floor as a thin visualization slab whose top face is at the declared
elevation. Level order is never used to calculate height.

```dart
DigitScene3DView(
  levels: const [
    DigitSceneLevel(
      id: 'ground',
      label: 'Ground floor',
      centerX: 10,
      centerY: 8,
      width: 20,
      depth: 16,
      elevation: 0,
    ),
    DigitSceneLevel(
      id: 'first',
      label: 'First floor',
      centerX: 10,
      centerY: 8,
      width: 20,
      depth: 16,
      elevation: 3.2,
    ),
  ],
  visibleLevelIds: const {'ground', 'first'},
  boxes: const [
    DigitSceneBox(
      id: 'table-01',
      label: 'Ground floor table',
      centerX: 4,
      centerY: 3,
      elevation: 0,
      width: 1.8,
      depth: 0.9,
      height: 0.75,
      levelId: 'ground',
    ),
  ],
  assets: const [],
)
```

`visibleLevelIds: null` shows every declared level; an empty set hides all
level-scoped objects. Objects without a `levelId` remain global and visible.
`showLevelFloors: false` hides floor slabs without hiding level contents.
Filtering is presentation state only: it does not change the document,
selection identity or persistence. The host owns the canonical level model,
membership, permissions and selected-level UI.

## Explicit limitations

This remains read-only visualization. It does not write transforms back to
Digit, provide volumetric editing, or replace the editor's selection/session
model. Pointer selection only reports stable IDs; the host applies its own
selection, permissions, focus and history rules. Floor/hierarchy mapping,
GPU lifecycle stress tests and representative-device profiling remain open.
This is a visualization-only adapter. It does not write transforms back to
Digit, load imported GLB assets, map floors/hierarchy or provide production
resource-budget policies. Ray picking is currently axis-aligned geometry-space
intersection; the current adapter handles tap-to-selection only, while richer
pointer capture/hover and rotated/imported mesh picking remain future work. Volumetric editing remains MP3 and
must use the shared editor command/history path.

# Optional Digit Studio 3D adapter

This package connects the existing Digit Studio workbench to the optional
`alhambra_digit_visualization_3d` renderer without making 3D a dependency of
`digit_studio`.

## Opt in from the host application

Add `alhambra_digit_studio_3d` to the host application's dependencies and
provide its builder to the existing Studio screen:

```dart
import 'package:digit_studio/digit_studio.dart';
import 'package:alhambra_digit_studio_3d/digit_studio_3d.dart';

StudioScreen(scene3DBuilder: buildDigitStudio3DView)
```

When the builder is absent, Studio's 3D toolbar option stays disabled and the
2D/isometric package graph remains unchanged. The optional adapter requires
Flutter 3.47.6+ because its renderer uses Flutter Scene.

## Shared editor state

The adapter receives the same immutable `LayoutSchema` and selected stable
IDs as the 2D/isometric canvas. Pointer picks call back into
`StudioController.selectOnly`; selected primitive boxes are highlighted from
the host-provided selected-ID set. The renderer does not create another
document, selection store, history or command path. Switching perspectives
does not commit a document revision.

## Current geometry boundary

Studio's current persisted layout schema contains plan position, footprint,
rotation and hierarchy metadata, but does not yet define canonical physical
height or a persisted floor/level model. This adapter maps the layout to one
explicit ground-level visualization and uses a small illustrative extrusion
(`0.6` layout units) for boxes. It is preview geometry only and is never
written into the layout JSON or editor history.

Parent/child containment is retained in the source Studio schema but is not yet
represented as transform-parenting in the 3D scene graph. Multi-floor mapping
must wait for a canonical Studio/spatial level contract rather than inferring
levels from list order or labels. Runtime status overlays and domain-specific
3D asset variants are also outside this first host adapter.

This adapter is read-only. Volumetric transforms remain gated on the shared
spatial model and command/history path.

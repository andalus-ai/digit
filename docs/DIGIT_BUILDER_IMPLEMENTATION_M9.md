# Shared layout implementation M9

**Status:** first Flutter 2D canvas implementation added; runtime verification pending.
**Package:** modules/tools/digit_editor (alhambra_digit_editor).

## Implemented

- Adds an optional Flutter package depending on the pure-Dart layout core and
  editor interaction core. Neither core package gains a Flutter dependency.
- Adds LayoutEditorCanvas, a generic CustomPainter-based 2D surface.
- Renders namespaced node kinds as fallback labels and node geometry as
  rectangles.
- Supports tap selection, drag-to-move for selected nodes, empty-space pan and
  two-pointer pinch zoom.
- Optional grid display and grid-snapped movement.
- Completed moves are committed once to local LayoutDocumentHistory and
  emitted through onDocumentChanged.
- Adds a widget test for generic rendering and selection callback.

## Boundaries and deferred work

- No POS, Dashboard or Restaurant-specific renderer or domain policy.
- No consumer migration or legacy builder deletion.
- Resize handles, multi-select gestures, alignment guides, smart snapping,
  keyboard editing, per-node accessibility actions, layers/z-order,
  asset/image/background management and export/import UI remain future work.
- 3D and webcam/AI monitoring remain separate later capabilities; neither
  belongs in this 2D editor package.

## Validation

Widget tests are authored but have not been run in the owning checkout.
Flutter format, dependency resolution, analysis and tests remain required.

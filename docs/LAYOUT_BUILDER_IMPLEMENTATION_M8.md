# Shared layout implementation M8

**Status:** framework-neutral 2D editor interaction primitives added; runtime verification pending.
**Base:** merged M7 document editing contract.
**Scope:** viewport transform, selection, grid snapping and transient move/resize gestures.

## Implemented

- Adds the separate pure-Dart alhambra_digit_editor_core package. The
  document/geometry core remains free of editor-session and Flutter concerns.
- LayoutViewport maps world and screen coordinates, pans in screen space and
  zooms around an anchor without moving the world point beneath it. Scale bounds
  are configurable and enforced.
- EditorSelection supports stable node-ID selection, toggling, de-duplication
  and selected-node aggregate bounds.
- LayoutSnapSettings supports optional grid snapping for gesture deltas and
  rectangle origins.
- LayoutGesture holds a transient draft for move/resize, recomputes pointer
  movement from the original snapshot to avoid cumulative drift, and supports
  cancel/finish. The host can commit the finished document once to
  LayoutDocumentHistory for one undo step.
- Adds tests for coordinate transforms, anchored zoom, scale validation,
  selection bounds, grid snapping, atomic gesture completion and cancellation.

## Explicitly deferred

- Flutter canvas/widgets, pointer routing, touch gesture arbitration and
  accessibility/keyboard UI.
- Alignment guides, smart snapping, resize handles/aspect-ratio constraints,
  layers/z-order and viewport persistence.
- Restaurant floor/area/table/seat catalogs and physical placement validation.
- Persistence, multi-user collaboration, realtime state and 3D rendering.

## Validation

Tests are authored but have not been run in the owning checkout. Dart format,
dependency resolution, analyzer and package tests remain required. No consumer
migration or legacy builder removal is included.

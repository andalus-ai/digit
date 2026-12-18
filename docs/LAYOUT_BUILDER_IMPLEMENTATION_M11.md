# Layout Builder Implementation M11 — Constrained 2D Resizing

## Outcome

M11 adds a domain-neutral resize geometry contract to the pure-Dart editor
interaction package and wires it into the shared Flutter canvas.

## Core contract

- \`LayoutResizeHandle\` describes the four draggable corners.
- \`LayoutResizeConstraints\` validates positive minimum dimensions and optional
  maximum dimensions.
- \`resizeLayoutRect\` computes a new rectangle from the original rectangle,
  handle and world-space pointer delta.
- The opposite corner remains fixed throughout the resize.
- Grid snapping applies to the dragged edges; the fixed anchor is not moved.
- Non-finite deltas and invalid constraints are rejected.
- The helper does not mutate a document or domain entity.

## Canvas behavior

- A single selected node exposes four corner handles.
- Touch/pointer hit testing uses a scale-adjusted target around each handle.
- Dragging a handle creates a transient gesture draft.
- Minimum dimensions are enforced; the completed resize is committed once.
- Existing move, pan, pinch-zoom and extension renderer behavior remains in
  the same generic canvas.
- The shared editor does not enforce Restaurant-specific physical clearance,
  wall/door constraints or table-capacity rules.

## Tests added

- Pure-Dart geometry tests cover all four corners and fixed-anchor behavior.
- Tests cover minimum/maximum dimensions, grid snapping and invalid inputs.
- A Flutter widget test covers a completed corner resize and one revision
  commit.

Tests are authored but not executed in this environment. Flutter formatting,
analysis, package resolution and both pure-Dart and widget test suites must be
verified in a Flutter-enabled checkout/CI.

## Not included

Multi-selection gestures, group resize, alignment guides, keyboard editing,
layer management, per-node accessibility actions, asset management,
import/export UI and 3D remain separate milestones.

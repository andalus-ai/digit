# Layout Builder M31 — Pointer-Driven Shape Path Editing

## Scope

M31 adds an optional pointer-driven path editor to the M29/M30 shape editor
package.

- Renders normalized vector paths and visible anchor/control handles.
- Supports selecting and dragging move/line anchors, quadratic control/anchor
  points, and cubic control1/control2/anchor points.
- Supports optional normalized grid snapping.
- Emits transient immutable drafts through `onChanged` and one completion
  callback through `onChangeEnd`, allowing the host to commit one history
  operation per completed drag.
- Draws control guides to make curve relationships visible.

## Integration contract

Embed `LayoutShapePathEditor` in the host's shape editing panel and provide
the selected immutable `LayoutShapeDefinition`. During a drag, treat
`onChanged` as transient preview state. Commit only the final definition from
`onChangeEnd` through the host's existing document/asset history workflow.
Publishing a changed definition must create a new immutable asset version.

The editor uses normalized 0..1 coordinates and does not modify layout node
world geometry, physical dimensions, shared catalog entries or existing
published versions. The host owns undo/redo, version allocation, persistence,
authorization, audit and conflict handling.

## Boundaries

- No changes to the shared layout canvas, document model or gesture engine.
- No storage, network, database, asset upload or tenant authorization.
- No direct Restaurant table/seat/clearance manipulation.
- Composite part transforms and multi-contour topology editing remain separate
  future work.

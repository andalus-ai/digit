# Digit Editor Core

Framework-neutral interaction primitives for 2D spatial editors. This package
depends on `alhambra_digit_core` and has no Flutter, Riverpod or domain
dependencies.

## Public capabilities

- **Viewport** — world/screen coordinate conversion, pan and anchor-preserving
  zoom with configurable scale bounds.
- **Selection** — immutable single/multi-selection state and selected-node
  visual bounds.
- **Snapping** — optional grid snapping and threshold-based alignment against
  unselected node edges/centers.
- **Arrange** — pure document commands for six alignment modes, equal-gap
  distribution on either axis, and atomic group resize.
- **Gesture drafts** — transient move/resize calculations, cancellation and
  one-shot completion suitable for a single document-history commit.

## Transaction semantics

Gesture helpers calculate immutable drafts from their original base snapshot;
they do not own persistence or a long-lived history. A Flutter/editor adapter
should:

1. Create one gesture from the current immutable document and selection.
2. Recompute drafts from that original base during pointer movement.
3. Render previews locally without persisting or creating undo entries.
4. Commit the finished document once when the gesture completes, or discard it
   on cancellation.

Alignment preserves node dimensions. Equal distribution preserves node sizes
and fixes the outermost nodes in spatial order; free space between their outer
edges is split into equal gaps and requires at least three nodes. Group resize
maps the selected bounds to a target rectangle and applies the same X/Y scale
to every node, rejecting non-positive bounds and results below configured
minimum dimensions.

These operations alter editor-node geometry only. Domain entity IDs and opaque
extension properties are preserved. Hosts remain responsible for domain
validation, persistence, authorization and concurrency. Restaurant capacity,
clearance, circulation and accessibility are not generic arrange constraints.

## Adapter boundary

A Flutter/editor adapter owns pointer and touch events, hit testing, rendering,
accessibility semantics, keyboard shortcuts, selection handles, command
surfaces and frame scheduling. It should use this package for pure spatial
interaction math rather than duplicating gesture/arrange algorithms in each
domain application.

This package deliberately does not define domain catalogs, palettes,
inspectors, workflows, persistence, collaboration, realtime operational state
or 3D rendering. Those belong to reusable extension packages or the host.

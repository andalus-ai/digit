# Alhambra Layout Editor Core

Framework-neutral interaction primitives for 2D layout editors. This package
depends on alhambra_digit_core and does not depend on Flutter, Riverpod or
any vertical domain.

## Included

- LayoutViewport: world/screen coordinate conversion, pan and anchor-preserving
  zoom with configurable scale bounds.
- EditorSelection: single/multi-selection state and selected-node bounds.
- LayoutSnapSettings and LayoutAlignmentSnapper: grid snapping plus threshold-
  based alignment of selected bounds to unselected node edges/centers.
- LayoutArrange: pure document commands for six alignment modes, equal edge-gap
  distribution on either axis, and atomic affine group resize with minimum-size
  enforcement.
- LayoutGesture: transient move/resize drafts, cancellation and one-shot
  completion suitable for a single LayoutDocumentHistory.commit.

## Arrange semantics

Alignment preserves each node's dimensions. Equal distribution preserves node
sizes and fixes the outermost nodes in spatial order; the free space between
their outer edges is split into equal gaps. Distribution requires at least
three nodes. Group resize maps the selected group's original bounding box to a
target rectangle and applies the same X/Y scale to every node. It rejects
non-positive target bounds and any result below configured per-node minimum
dimensions. Each successful command creates exactly one document revision.

These operations alter editor-node geometry only. Domain entity IDs and
properties are preserved; hosts remain responsible for domain validation and
persistence. Restaurant capacity, clearance, circulation and accessibility
are not generic arrange constraints.

## UI adapter responsibilities

A Flutter/editor adapter owns pointer and touch events, hit testing, rendering,
accessibility semantics, keyboard shortcuts, selection handles, arrange command surfaces, alignment-guide presentation
and frame scheduling. It should update a gesture draft during
pointer movement and commit once at gesture completion, never commit per frame.

This package deliberately does not define restaurant floors/tables/seats,
POS catalog widgets, dashboard widgets, persistence, collaboration, realtime
operational state, or 3D rendering. Smart alignment is editor feedback only;
physical clearance and placement constraints remain vertical-domain concerns.

## Arrange semantics

Alignment preserves node dimensions. Equal distribution preserves node sizes and fixes the outermost nodes in spatial order; free space between their outer edges is split into equal gaps and at least three nodes are required. Group resize maps the selected bounds to a target rectangle and applies the same X/Y scale to every node. It rejects non-positive target bounds and results below configured per-node minimum dimensions. Each successful command creates one document revision.

These operations alter editor-node geometry only. Domain entity IDs and extension properties are preserved; hosts remain responsible for domain validation and persistence. Restaurant capacity, clearance, circulation and accessibility are not generic arrange constraints.

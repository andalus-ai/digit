# Layout Builder M14 — Arrange Commands and Group Resize

## Goal

Provide reusable, framework-neutral operations for arranging multiple selected
nodes without coupling the shared editor to POS, Dashboard or Restaurant.

## Delivered contract

- Six alignment commands: left, horizontal center, right, top, vertical center,
  bottom. Alignment preserves node dimensions.
- Horizontal and vertical equal distribution. Nodes are sorted by their spatial
  start coordinate; the first and last remain fixed; the available space
  between their outer edges is divided into equal edge gaps. Node dimensions
  remain unchanged. At least three nodes are required.
- Group resize maps the original selection bounds to a target rectangle and
  applies one affine X/Y scale to all selected nodes. Per-node minimum width and
  height are enforced; invalid transforms fail atomically.
- Every successful command produces at most one new LayoutDocument revision,
  independent of selection size. No-op commands return the original document.

## Boundaries

These are generic editor geometry operations only. They preserve node IDs,
kind/version, domain entity bindings and extension properties. They do not
create/delete/rebind business entities or perform Restaurant placement rules,
clearance, circulation, accessibility, capacity, wall/door or occupancy checks.
The host/domain extension must validate before persistence.

Group resize is a document command in this milestone; interactive group handles,
keyboard shortcuts, command toolbar/menus, undo UI wiring and accessibility
command mapping remain presentation work for a later milestone.

## Validation status

Unit tests are included for alignment, both distribution axes, group scaling,
minimum-size rejection, atomic revision behavior and no-op selections. They
have not been executed in a Flutter/Dart-enabled checkout for this change.

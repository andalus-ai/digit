# Layout Builder M15 — Arrange UI and Group Resize

## Goal

Connect the M14 framework-neutral arrange commands to the shared Flutter canvas without introducing vertical-domain behavior into the editor.

## Delivered

- Repair the M14 bounds reducer implementation so it uses its local strongly typed min/max reducers rather than unresolved `math.min` / `math.max` references.
- Display a horizontally scrollable arrange toolbar when multiple nodes are selected.
- Expose six alignment commands and horizontal/vertical equal-edge-gap distribution.
- Add Ctrl/Cmd+Shift keyboard shortcuts for all eight arrange commands when the editor has focus.
- Render a selection bounding outline and four corner handles for both single and multi-selection.
- Resize a group by mapping its original bounding rectangle to a positive target rectangle and applying the shared affine transform to all selected nodes.
- Keep group resize drafts transient during pointer movement and commit one document revision when the gesture ends.
- Increase handle hit areas for touch use; the visible affordances remain compact.
- Add widget tests for toolbar alignment, keyboard alignment and one-commit group resize.

## Interaction contract

The toolbar is only shown for multi-selection. Single-node resizing retains the existing resize helper and constraints. Multi-selection resizing uses `LayoutArrange.resizeGroup`; the opposite group corner remains fixed and the group cannot collapse below the editor's minimum group extent. The transform is independent on X/Y and therefore does not enforce aspect ratio.

The visible toolbar is the touch-friendly primary command path. Keyboard shortcuts are an additional path and require canvas focus. Distribution remains a no-op for fewer than three selected nodes as defined by M14.

## Domain boundaries

All commands update layout-node geometry only. Node IDs, kind/version, domain entity references and extension properties remain unchanged. The editor does not create/delete/rebind business entities or validate Restaurant capacity, clearance, circulation, accessibility, walls, doors or occupancy. The host/domain extension must validate before persistence.

## Validation status

Widget tests are authored for toolbar alignment, keyboard alignment and group resize. They have not been executed in a Flutter-enabled checkout. Formatting, dependency resolution, analysis and tests remain required. The user-provided Flutter baseline is 3.50.1 stable; runtime verification against that checkout is still outstanding.

# Layout Builder M33 — Composite Part Direct Manipulation

## Scope

M33 connects composite-part editing to the existing shared Flutter canvas.

- Add extension-owned custom gesture capture hooks to `LayoutEditorCanvas`.
- Keep the shared canvas as the sole pointer router and gesture arena.
- Add `LayoutCompositePartCanvasInteraction` to hit-test parts in the selected composite node and delegate move, resize and rotation to the pure interaction controller.
- Convert screen/world pointer coordinates through viewport and node transforms, including the node transform pivot.
- Add `LayoutCompositePartHandleOverlay` for selected-part outline, corner handles and rotation affordance. The overlay is paint-only and ignores pointers.
- Support normalized grid snapping for move and resize.
- Cancel an active part gesture when a multi-pointer pinch zoom takes over.
- Preserve exact child asset ID/version references and publish only through host-owned immutable versioning.

## Shared canvas extension contract

The shared canvas exposes optional callbacks:

- `onCustomGestureStart(document, selectedNodeIds, worldPointer)` returns true only when an extension captures the gesture.
- `onCustomGestureUpdate(worldPointer)` receives world-space updates while captured.
- `onCustomGestureEnd()` completes the captured operation.
- `onCustomGestureCancel()` abandons it, including when pinch zoom takes over.

A false start result leaves existing canvas behavior unchanged. The hook is evaluated after the shared rotation handle and before generic node resize/move. This lets a selected composite extension claim a part-level hit without changing generic document or domain semantics.

## Composite interaction

The extension adapter resolves the selected node's exact shape asset ID/version from the supplied catalog. It declines capture for non-shape nodes, non-composite assets, missing versions, locked/hidden nodes, multi-selection and pointers outside editable part hit regions.

Part hit testing follows draw order from front to back. Four corner handles resize around the opposite corner; a rotation handle rotates around the part center; the body moves the part. Part transforms are interpreted in normalized composite coordinates and account for part rotation. Node rotation and pivot are inverted before converting pointer coordinates.

The handle overlay uses the same node geometry, viewport transform and node transform as the canvas. It paints but never handles input.

## Transaction and ownership

Pointer updates produce immutable draft definitions. A normal gesture completion emits one final definition. A pinch takeover cancels the part edit and leaves the last persisted definition unchanged. The host owns applying the final definition to its asset library, allocating a new immutable composite version, persistence, undo/redo, authorization, tenant scope, audit and concurrency handling.

## Validation

Pure-Dart tests cover normalized move, opposite-corner resize, rotation, snapping, exact child reference preservation and cancellation. Flutter canvas tests cover custom gesture capture, world-coordinate updates and completion. These tests are authored but require execution in the owning Flutter workspace; no runtime validation is claimed by this PR.

## Non-goals

- No second canvas, gesture arena, pointer router or document model.
- No mutation of published composite or child assets.
- No new persistence, storage, authorization or realtime transport.
- No Restaurant physical layout/circulation/clearance semantics.

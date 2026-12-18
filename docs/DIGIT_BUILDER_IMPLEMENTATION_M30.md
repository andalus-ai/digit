# Layout Builder M30 — Shape Inspector and Path Editing

## Scope

M30 extends the optional M29 shape/editor integration without changing the shared canvas gesture engine or core shape schema.

- `LayoutShapePathEditing` provides immutable, validated edits to normalized path anchors and quadratic/cubic control points.
- `LayoutShapeInspector` edits per-placement fill, stroke, stroke width and rotation on the layout node.
- Inspector changes are callback-driven immutable node updates. The host commits completed UI interactions through the existing document/history boundary.
- Shape source definitions remain immutable. Path edits create an unpublished candidate definition; publishing must create a new immutable asset version.

## Ownership and invariants

- Path coordinates remain finite and normalized to 0..1.
- Only points that exist for a command can be edited; malformed command shapes are rejected by the existing core validator.
- Inspector presentation properties belong to the placement node, not to the shared asset definition.
- Rotation is presentation metadata; it does not rewrite source path commands, node world geometry, floor calibration or physical measurements.
- The host owns asset version creation, authorization, persistence, audit, undo grouping and conflict handling.
- Restaurant owns physical table/seat/clearance/capacity constraints.
- No new document model, renderer registry, canvas or gesture engine is added.

## Integration

Use `LayoutShapeInspector` beside the existing canvas and pass the selected shape node. Its `onNodeChanged` callback should commit one updated document snapshot through the host's existing history boundary. For path editing, use `LayoutShapePathEditing.movePoint` or `replaceCommand`, then publish the resulting definition as a new asset version through the host asset-library workflow.

This milestone delivers immutable path-editing operations and a property inspector surface. Pointer-driven anchor handles and composite-part manipulation remain a follow-up interaction milestone.

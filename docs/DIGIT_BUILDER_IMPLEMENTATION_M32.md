# Layout Builder M32 — Composite Shape Editing

## Scope

M32 adds immutable, version-safe editing operations for reusable composite
shape definitions and an optional Flutter inspector.

- Select individual parts from the composite's ordered part list.
- Move, resize and rotate one part in normalized parent coordinates.
- Duplicate, remove and reorder parts without changing child asset references.
- Align left/top edges and distribute three or more parts with equal gaps.
- Resolve part labels only from the supplied immutable catalog snapshot.
- Display an explicit missing-version state rather than substituting a newer asset.
- Emit transient slider candidates and one completion callback at gesture end.

## Contracts

`LayoutCompositeShapeEditing` is pure immutable transformation logic. Every
operation validates the resulting composite and preserves the composite's
identity plus every child part's exact asset ID/version reference.

Part order is draw order. Reordering changes only list order. Duplicating a part
creates another placement that points to the same immutable child version; it
does not duplicate the child asset itself. Removing a part does not delete or
archive the referenced asset.

Distribution preserves each part's dimensions and the first/last outer edges.
It rejects overlap configurations that cannot be evenly distributed without
changing dimensions. Out-of-bounds edits are rejected, not silently clamped.

## Host integration

Embed `LayoutCompositeShapeInspector` with an authorized
`LayoutShapeCatalogSnapshot`. Treat `onChanged` as preview state and
`onChangeEnd` as the durable history boundary. Atomic toolbar operations
emit one candidate and one completion callback.

Adding a part from a palette remains a host action: the host selects an exact
authorized asset version and calls `LayoutCompositeShapeEditing.addPart`.
The editor package does not broaden catalog access or infer a latest version.

Publishing a changed composite must create a new immutable asset version.
Hosts own persistence, tenant/user authorization, asset version allocation,
undo/redo, audit, concurrency and conflict handling. Existing published
layouts and composites must continue resolving their pinned child versions.

## Non-goals

- No mutation of published child assets or in-place composite version updates.
- No storage, network, database or tenant authorization implementation.
- No change to the shared layout document/node schema.
- No Restaurant table/seat semantics or physical clearance validation.
- No replacement of the shared editor canvas or its gesture engine.

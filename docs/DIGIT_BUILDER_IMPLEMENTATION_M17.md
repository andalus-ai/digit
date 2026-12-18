# Layout Builder M17 — Object Management and History

## Goal

Provide common object editing operations in the reusable 2D editor without adding POS, Dashboard or Restaurant business semantics.

## Delivered

- Optional editor-facing `LayoutNode.name` and flat `groupId` metadata.
- Immutable rename operation with nonblank validation.
- Atomic multi-object duplicate and delete operations.
- Atomic flat group and multi-group ungroup operations.
- Duplicate copies preserve visual properties and labels but receive new editor IDs, reset to visible/unlocked, and clear domain entity/group references.
- Flutter toolbar for rename, duplicate, delete, group, ungroup, undo and redo.
- Keyboard shortcuts: Ctrl/Cmd+D duplicate, Ctrl/Cmd+G group, Ctrl/Cmd+Shift+G ungroup, Delete/Backspace delete, Ctrl/Cmd+Z undo, Ctrl/Cmd+Y redo.
- Optional host-provided `createEditorId(prefix)` callback; local fallback IDs are session identifiers only.
- Preserve local history when a host echoes the exact document snapshot emitted by the editor.
- Tests for core operations, atomic revisions, identity boundaries and widget interactions.

## Invariants

- Names are editor labels; extension kind remains the rendering/dispatch identity.
- Group IDs are flat editor metadata only; no nesting or domain hierarchy is implied.
- Group/ungroup, duplicate and delete operate atomically, with one revision per command.
- Duplicate never creates a domain entity or duplicates its reference.
- Undo/redo is local snapshot history, not collaboration, audit or server concurrency control.
- External replacement of the current document resets local history; host echo of the current emitted snapshot must not.

## Persistence boundary

The legacy codec remains a raw legacy-payload passthrough. New name and group fields are currently in-memory editing contracts and are not automatically serialized into legacy exports. A versioned canonical schema and migration are required before durable round-trip is promised.

## Deferred

- Hierarchical groups, folders, reusable symbols/components and object nesting.
- Background/image assets, opacity, asset upload/import/export and asset reference lifecycle.
- 3D scene/object management and realtime webcam/AI overlays.
- Domain-specific object policies and physical constraints remain extension-owned.

## Validation

Tests are authored but not executed in a Flutter/Dart-enabled checkout. Run formatting, dependency resolution, analysis and tests for `digit_core`, `digit_editor_core` and `digit_editor` in the owning Flutter 3.50.1 stable checkout before merge.

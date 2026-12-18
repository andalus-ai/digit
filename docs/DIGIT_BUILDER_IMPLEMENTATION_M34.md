# Layout Builder M34 — Composite Part Selection and Workflow

## Goal

Complete the editing workflow for reusable composite shapes without introducing
a second canvas, a new persistence format, or domain-specific behavior.

## Delivered contracts

- `LayoutCompositePartSelection`: immutable multi-selection with toggle,
  select-all and clear operations.
- `LayoutCompositePartWorkflow`: immutable move, copy, paste and delete for
  selected parts.
- `LayoutCompositePartClipboard`: in-memory part metadata payload. It retains
  exact child asset ID/version references and never contains binary data.
- `LayoutCompositePartKeyboard`: platform-neutral keyboard command intent for
  directional nudging and rotation, including fine movement.
- `LayoutCompositePartHierarchy`: accessible callback-driven hierarchy with
  multi-select checkboxes and exact-version missing-reference indication.

## Identity and revision safety

The current `LayoutShapePart` schema has no stable part identifier. M34
therefore deliberately treats indices as transient addresses scoped to the
exact immutable definition instance. A selection validates that identity and
rejects use against a different definition revision. Hosts must rebuild or
clear selection after accepting a changed definition or changing draw order.
Do not persist selection indices or claim that an index is a durable part ID.

A future schema migration may add stable part IDs after compatibility and
serialization impacts are audited. M34 does not silently introduce an ID field
or rewrite existing composite JSON.

## Transaction boundary

Each operation returns a candidate immutable definition. The host should
publish one new immutable composite asset version and one undo/history entry
per user command, not per selected part. Paste validates normalized bounds and
rejects the whole operation if any pasted part cannot fit. It never clips
geometry, changes child versions, or resolves a newer version implicitly.

## Ownership

- Shared canvas remains the sole pointer router.
- Shape editor owns selection and pure editing command contracts.
- Host owns OS clipboard integration, keyboard focus/key mapping, accessible
  command toolbar, undo/redo, version allocation, persistence, authorization,
  tenant scope, audit and conflict handling.
- Restaurant owns physical venue/floor/table/seat semantics, capacity,
  circulation, clearance and operational state.
- Asset bytes and storage remain outside the clipboard payload.

## Validation status

Unit tests cover selection revision binding, multi-part copy/paste, movement,
rotation, deletion safety and keyboard fine nudging. Tests are authored but
have not been executed in this environment. Run format, dependency resolution,
analysis and the package's Flutter tests in the owning Flutter workspace.

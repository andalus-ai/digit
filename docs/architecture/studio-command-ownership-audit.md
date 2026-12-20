# Studio Command Ownership Audit (D2d.4a)

## Decision

The production Studio path must migrate as one application boundary, not as a canvas replacement. The existing `StudioController` is the current owner of `LayoutSchema` mutations and a bounded undo/redo stack. `DigitStudioEditorSession` owns a Core `LayoutDocument`, the lossless Studio sidecar and a separate `DigitDocumentHistory`. Both cannot remain authoritative for the same document edits.

D2d.4a establishes the command inventory and migration contract. It does not mount the shared canvas or claim that the production controller has migrated.

## Existing command inventory

| Capability | Current owner/API | Existing semantics to preserve | Shared-editor target |
|---|---|---|---|
| Domain switch / clear / rename layout | `StudioController.switchDomain/clearLayout/renameLayout` | Domain defaults; clear resets elements; layout name retained on domain switch | Session-level document replacement/metadata command; domain defaults remain in Studio |
| Add from palette | `addElement` | Domain type defaults, grid snapping, generated stable ID, optional parent | Host resolves preset and creates a Core node plus explicit sidecar defaults |
| Select / multi-select | `selectOnly/selectMultiple/addToSelection/toggleSelection/clearSelection/selectAll` | Selection is UI state and pruned when nodes disappear | Shared editor selection; no duplicate selection store in the document session |
| Move / group move / nudge | `beginInteraction/moveElement/moveSelectedBy/nudgeSelected` | Locked-node protection; optional grid snapping for single-node move; preserve group offsets | Shared canvas gesture/command, one commit at gesture completion |
| Resize / rotate | `resizeElement/resizeElementSilently/rotateElement/rotateElementTo` | Locked-node protection; normalize rotation; continuous gestures create one undo step | Shared geometry operations; previews transient, final operation committed once |
| Label / domain properties | `renameElement/setElementProperty` | Preserve extension property map | Generic label in Core; domain-specific data remains sidecar/extension data |
| Status | `setElementStatus/setElementStatusSilently/setSelectedStatus` | Design-time status changes are undoable; simulation/telemetry is silent | Separate runtime projection; no live telemetry in Core geometry history |
| Lock | `setLocked/toggleLockSelected` | Locked nodes cannot be moved/resized/rotated | Core lock state with host policy |
| Arrange / z-order | `bringToFront/sendToBack` | Element list order is render/stacking order | Explicit ordering command; preserve legacy JSON order |
| Delete / duplicate | `removeElement/removeSelected/duplicateSelected` | Cascade child deletion; duplicate descendants; remap parent IDs; offset copies; select copies | Shared generic commands plus host-owned descendant/identity policy |
| Snap / mode | `toggleSnap/setMode` | Snap is editor preference; operate mode is read-only | UI preference and host mode, not canonical geometry history |
| Generator | `generate` via `GeneratorRegistry` | Domain-aware output; one undo step | Generator emits a batch of node changes through the same session command boundary |
| Undo / redo | `undo/redo` and private `_undoStack/_redoStack` | Bounded history (50); redo cleared on new edit | One authoritative session history; remove legacy stacks only after all commands use it |
| Import / export | `importJson/exportJson` | Accept legacy schema JSON and retain compatible shape | Lossless paired JSON open/export; validate unknown-field round trip |
| Save / load / delete | `saveToRepository/loadFromRepository/deleteFromRepository` | Repository provider abstraction and saved-layout refresh | Persist complete paired Studio JSON; keep schema-only repository adapter during transition |

## Ownership rules

1. Exactly one document source of truth per active editing route.
2. Exactly one undo/redo history per document. Never mirror every edit into both `StudioController` stacks and `DigitStudioEditorSession`.
3. The paired `DigitStudioDocument` is the persistence unit for the new route; Core-only serialization is not a lossless substitute for Studio JSON.
4. Selection, viewport, tool mode and panel visibility are editor/UI state, not document sidecar data.
5. Runtime status and telemetry are projections with source/freshness semantics, not geometry history.
6. Domain catalogs, defaults, generators and domain validation remain in Studio/domain extensions; `digit_editor` remains domain-neutral.
7. Every batch operation (generator, duplicate-with-descendants, multi-delete) is one transaction and one undo entry.
8. Every gesture has transient previews and one final commit. No per-frame history writes.
9. Document replacement (open/import/domain switch) replaces Core document and sidecar atomically and validates identity/revision.
10. Stable node IDs, parent relationships, unknown root/element fields and element ordering must survive round trips.

## Migration slices and exit criteria

### D2d.4a — session-backed host state

- Introduce a host application state/controller whose authoritative document is `DigitStudioEditorSession`.
- Define explicit projection from the paired session to legacy read-only Studio views; do not make a second writable `LayoutSchema` copy.
- Add a single document replacement path for open/import/domain switch.
- Keep the existing `StudioController` route unchanged until parity tests cover all current consumers.
- Test unknown root/element fields, status, parent IDs, stable IDs, document identity and revision conflicts.

### D2d.4b — geometry and selection

- Mount the shared editor in an opt-in route.
- Route selection to editor UI state and completed geometry operations to the session.
- Verify one session history entry per completed move/resize/rotate/group operation.

### D2d.4c — palette and inspector

- Route add/rename/resize/rotate/lock/property edits through host commands.
- Keep domain-specific fields and operational state in the host/sidecar.

### D2d.4d — arrange, layers and generators

- Preserve order, hierarchy, cascade behavior and generator semantics.
- Treat each batch as one transaction with host-generated collision-safe IDs.

### D2d.4e — persistence and toolbar

- Persist and restore the complete paired JSON document.
- Route toolbar and keyboard undo/redo to the session.
- Retain schema-only repository compatibility until migration evidence permits a versioned storage change.

## Current status

This audit is documentation and migration-contract work only. The production `StudioScreen` still uses `LayoutCanvas` and `StudioController`. The opt-in shared-editor composition/history PR is not a production rollout gate until its branch is reconciled with current `main` and CI is green.

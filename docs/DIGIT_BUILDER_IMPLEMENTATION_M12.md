# Layout Builder Implementation M12 — Multi-selection and Group Movement

## Outcome

M12 adds modifier-based multi-selection to the shared Flutter canvas and enables atomic group movement using the existing framework-neutral gesture contract.

## Interaction

- Tap selects one node.
- Shift+tap toggles a node into or out of the current selection.
- Shift+tap on a selected node removes it from selection.
- Dragging any selected node moves the selected set by one shared world-space delta.
- Grid snapping is applied to the shared delta, preserving relative spacing.
- The gesture draft is recomputed from its original document snapshot.
- A completed group move emits one immutable document revision and one local history commit, never one commit per frame.
- Empty-space pan, pinch zoom and single-node corner resize remain supported.

## Boundaries

- Selection is editor-session state; it is not a domain entity or persisted business relationship.
- Group movement changes editor-node geometry only. It does not update domain records or their stable IDs.
- Restaurant-specific clearances, walls, doors, capacity and accessibility validation remain Restaurant-owned.
- Group resize and alignment guides are deliberately deferred.

## Validation

The interaction core already supports multiple selected IDs in one LayoutGesture.move; this milestone wires that capability into pointer selection and canvas interaction. Tests must be run in a Flutter-enabled checkout, including package resolution, formatting, analysis, pure-Dart tests and Flutter widget tests. No runtime result is claimed by this change.

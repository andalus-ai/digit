import 'package:alhambra_digit_core/digit_core.dart';

import '../domain/digit_schema.dart';
import '../domain/geometry.dart';
import 'digit_studio_document_adapter.dart';
import 'digit_studio_editor_bridge.dart';

/// One Studio editing session: a Core document and its Studio sidecar move
/// together through one paired undo/redo history.
///
/// The session deliberately does not own selection, viewport, gestures, runtime
/// status, persistence or authorization. Those remain with the shared editor UI
/// and the Studio host respectively.
final class DigitStudioEditorSession {
  DigitStudioEditorSession._(this._snapshot);

  DigitStudioDocument _snapshot;
  final List<DigitStudioDocument> _undo = [];
  final List<DigitStudioDocument> _redo = [];

  /// Opens the original persisted Studio JSON without narrowing unknown fields.
  factory DigitStudioEditorSession.openJson(Map<String, Object?> studioJson) =>
      DigitStudioEditorSession._(DigitStudioEditorBridge.openJson(studioJson));

  /// Opens a typed schema. Use [openJson] when unknown JSON fields matter.
  factory DigitStudioEditorSession.open(LayoutSchema schema) =>
      DigitStudioEditorSession._(DigitStudioEditorBridge.open(schema));

  DigitDocument get document => _snapshot.document;

  /// Paired adapter snapshot. Always corresponds to [document].
  DigitStudioDocument get snapshot => _snapshot;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Map<String, Object?> toStudioJson() => _snapshot.toStudioJson();

  /// Commits one completed Core operation as one paired undo step.
  ///
  /// [expectedRevision] is the revision the editor operation was based on.
  /// Preview frames must never be passed here. A stale operation is rejected
  /// rather than silently overwriting a newer session document.
  DigitStudioDocument commit(
    LayoutDocument next, {
    required int expectedRevision,
  }) {
    _checkExpectedRevision(expectedRevision);
    if (next.id != document.id) {
      throw ArgumentError('A Studio session cannot change document identity.');
    }
    if (next.revision <= document.revision) {
      throw ArgumentError('A committed document revision must increase.');
    }
    return _commitSnapshot(_snapshot.withDocument(next));
  }

  /// Changes one Studio-owned parent relationship in paired history.
  DigitStudioDocument setParent(
    String nodeId,
    String? parentId, {
    required int expectedRevision,
  }) =>
      setParents({nodeId: parentId}, expectedRevision: expectedRevision);

  /// Changes several Studio-owned parent relationships in one paired entry.
  DigitStudioDocument setParents(
    Map<String, String?> parentIds, {
    required int expectedRevision,
  }) {
    _checkExpectedRevision(expectedRevision);
    final changed = _snapshot.withParents(parentIds);
    if (identical(changed, _snapshot)) return _snapshot;
    final revisioned = changed.withDocument(
      _copyDocumentAtRevision(document.revision + 1),
    );
    return _commitSnapshot(revisioned);
  }

  /// Commits Core changes and sidecar metadata as one paired history entry.
  DigitStudioDocument commitWithParents(
    LayoutDocument next,
    Map<String, String?> parentIds, {
    required int expectedRevision,
  }) {
    _checkExpectedRevision(expectedRevision);
    if (next.id != document.id) {
      throw ArgumentError('A Studio session cannot change document identity.');
    }
    if (next.revision <= document.revision) {
      throw ArgumentError('A committed document revision must increase.');
    }
    final paired = _snapshot.withDocument(next).withParents(parentIds);
    return _commitSnapshot(paired);
  }
  /// Commits a generated Core document, hierarchy and canvas metadata as
  /// one paired undo/redo entry.
  DigitStudioDocument commitGenerated({
    required LayoutDocument next,
    required Map<String, String?> parentIds,
    required Size2D canvasSize,
    required double gridSize,
    required int expectedRevision,
  }) {
    _checkExpectedRevision(expectedRevision);
    if (next.id != document.id) {
      throw ArgumentError('A Studio session cannot change document identity.');
    }
    if (next.revision <= document.revision) {
      throw ArgumentError('A committed document revision must increase.');
    }
    final paired = _snapshot
        .withDocument(next)
        .withParents(parentIds)
        .withGeneratedCanvas(
          canvasSize: canvasSize,
          gridSize: gridSize,
          parentIds: parentIds,
        );
    return _commitSnapshot(paired);
  }

  DigitStudioDocument _commitSnapshot(DigitStudioDocument next) {
    if (next.document.id != document.id) {
      throw ArgumentError('A Studio session cannot change document identity.');
    }
    if (next.document.revision <= document.revision) {
      throw ArgumentError('A committed document revision must increase.');
    }
    _undo.add(_snapshot);
    _redo.clear();
    _snapshot = next;
    return _snapshot;
  }

  void _checkExpectedRevision(int expectedRevision) {
    if (expectedRevision != document.revision) {
      throw StateError(
        'Stale editor operation: expected revision $expectedRevision, '
        'current revision is ${document.revision}.',
      );
    }
  }

  LayoutDocument _copyDocumentAtRevision(int revision) => LayoutDocument(
        id: document.id,
        nodes: document.nodes,
        revision: revision,
      );

  /// Restores the complete paired snapshot as one history operation.
  DigitStudioDocument undo() {
    if (!canUndo) return _snapshot;
    _redo.add(_snapshot);
    final previous = _undo.removeLast();
    _snapshot = previous.withDocument(
      LayoutDocument(
        id: previous.document.id,
        nodes: previous.document.nodes,
        revision: document.revision + 1,
      ),
    );
    return _snapshot;
  }

  /// Reapplies the complete paired snapshot as one history operation.
  DigitStudioDocument redo() {
    if (!canRedo) return _snapshot;
    _undo.add(_snapshot);
    final next = _redo.removeLast();
    _snapshot = next.withDocument(
      LayoutDocument(
        id: next.document.id,
        nodes: next.document.nodes,
        revision: document.revision + 1,
      ),
    );
    return _snapshot;
  }
}

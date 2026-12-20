import 'package:alhambra_digit_core/digit_core.dart';

import '../domain/digit_schema.dart';
import 'digit_studio_document_adapter.dart';
import 'digit_studio_editor_bridge.dart';

/// One Studio editing session: a Core document and its Studio sidecar move
/// together through commit, undo, redo and serialization.
///
/// The session owns one local document history. It deliberately does not own
/// selection, viewport, gestures, runtime status, persistence or authorization.
/// Those remain with the shared editor UI and the Studio host respectively.
final class DigitStudioEditorSession {
  DigitStudioEditorSession._(this._history, this._snapshot);

  final DigitDocumentHistory _history;
  DigitStudioDocument _snapshot;

  /// Opens the original persisted Studio JSON without narrowing unknown fields.
  factory DigitStudioEditorSession.openJson(Map<String, Object?> studioJson) {
    final snapshot = DigitStudioEditorBridge.openJson(studioJson);
    return DigitStudioEditorSession._(
      DigitDocumentHistory(snapshot.document),
      snapshot,
    );
  }

  /// Opens a typed schema. Use [openJson] when unknown JSON fields matter.
  factory DigitStudioEditorSession.open(LayoutSchema schema) {
    final snapshot = DigitStudioEditorBridge.open(schema);
    return DigitStudioEditorSession._(
      DigitDocumentHistory(snapshot.document),
      snapshot,
    );
  }

  DigitDocument get document => _history.current;

  /// Paired adapter snapshot. Always corresponds to [document].
  DigitStudioDocument get snapshot => _snapshot;

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  Map<String, Object?> toStudioJson() => _snapshot.toStudioJson();

  /// Commits one completed shared-editor operation as one undo step.
  ///
  /// [expectedRevision] is the revision the editor operation was based on.
  /// Preview frames must never be passed here. A stale operation is rejected
  /// rather than silently overwriting a newer session document.
  DigitStudioDocument commit(
    LayoutDocument next, {
    required int expectedRevision,
  }) {
    if (expectedRevision != document.revision) {
      throw StateError(
        'Stale editor operation: expected revision $expectedRevision, '
        'current revision is ${document.revision}.',
      );
    }
    if (next.id != document.id) {
      throw ArgumentError('A Studio session cannot change document identity.');
    }
    if (next.revision <= document.revision) {
      throw ArgumentError('A committed document revision must increase.');
    }

    // Validate and prepare the paired sidecar before mutating history, so the
    // document and adapter snapshot are replaced atomically from the host view.
    final nextSnapshot = _snapshot.withDocument(next);
    _history.commit(next);
    _snapshot = nextSnapshot;
    return _snapshot;
  }

  /// Restores one history entry and carries the same Studio sidecar forward.
  DigitStudioDocument undo() {
    final restored = _history.undo();
    _snapshot = _snapshot.withDocument(restored);
    return _snapshot;
  }

  /// Reapplies one history entry and carries the same Studio sidecar forward.
  DigitStudioDocument redo() {
    final restored = _history.redo();
    _snapshot = _snapshot.withDocument(restored);
    return _snapshot;
  }
}

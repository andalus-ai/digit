import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/foundation.dart';

import '../domain/digit_schema.dart';
import 'digit_studio_document_adapter.dart';
import 'digit_studio_editor_session.dart';
import 'studio_state.dart';

/// Read-only UI projection of the session-backed Studio host.
///
/// The paired snapshot remains the sole owner of the paired Core document, Studio
/// sidecar and document history. [schema] is a compatibility projection for
/// existing Studio widgets; it must never be edited and written back as a
/// second source of truth.
final class DigitStudioHostState {
  DigitStudioHostState({
    required this.snapshot,
    required this.canUndo,
    required this.canRedo,
    required Set<String> selectedNodeIds,
    required this.mode,
    required this.snapToGrid,
  }) : selectedNodeIds = Set.unmodifiable(selectedNodeIds);

  final DigitStudioDocument snapshot;
  final bool canUndo;
  final bool canRedo;
  final Set<String> selectedNodeIds;
  final StudioMode mode;
  final bool snapToGrid;

  LayoutDocument get document => snapshot.document;

  /// A compatibility view for existing Studio presentation code.
  ///
  /// Mutations must be sent to [DigitStudioHostController], never applied to
  /// this projected schema. The paired session remains lossless even when
  /// this typed view omits extension fields.
  LayoutSchema get schema {
    final json = snapshot.toStudioJson();
    return LayoutSchema.fromJson(json.cast<String, dynamic>());
  }
}

/// Session-backed host boundary for the opt-in shared-editor route.
///
/// This controller intentionally does not replace [StudioController] or the
/// production Studio route yet. It proves the single-document/single-history
/// contract before commands and widgets are migrated in later slices.
final class DigitStudioHostController extends ChangeNotifier {
  DigitStudioHostController._(this._session);

  factory DigitStudioHostController.openJson(
    Map<String, Object?> studioJson,
  ) =>
      DigitStudioHostController._(
        DigitStudioEditorSession.openJson(studioJson),
      );

  factory DigitStudioHostController.open(LayoutSchema schema) =>
      DigitStudioHostController._(DigitStudioEditorSession.open(schema));

  DigitStudioEditorSession _session;
  Set<String> _selectedNodeIds = const {};
  StudioMode _mode = StudioMode.design;
  bool _snapToGrid = true;

  DigitStudioHostState get state => DigitStudioHostState(
        snapshot: _session.snapshot,
        canUndo: _session.canUndo,
        canRedo: _session.canRedo,
        selectedNodeIds: _selectedNodeIds,
        mode: _mode,
        snapToGrid: _snapToGrid,
      );

  LayoutDocument get document => _session.document;

  DigitStudioDocument get snapshot => _session.snapshot;

  /// Commits one completed document operation to the only active history.
  ///
  /// Pointer previews must not call this method. The editor should call it
  /// once after a gesture completes, using the revision captured at gesture
  /// start. Stale edits are rejected by [DigitStudioEditorSession].
  DigitStudioDocument commit(
    LayoutDocument next, {
    required int expectedRevision,
  }) {
    final committed = _session.commit(
      next,
      expectedRevision: expectedRevision,
    );
    _pruneSelection();
    notifyListeners();
    return committed;
  }

  DigitStudioDocument? undo() {
    if (!_session.canUndo) return null;
    final restored = _session.undo();
    _pruneSelection();
    notifyListeners();
    return restored;
  }

  DigitStudioDocument? redo() {
    if (!_session.canRedo) return null;
    final restored = _session.redo();
    _pruneSelection();
    notifyListeners();
    return restored;
  }

  /// Replaces Core document and sidecar together, resetting document history.
  ///
  /// Construct the new session before assigning it so malformed input cannot
  /// partially replace the currently active document.
  void replaceJson(Map<String, Object?> studioJson) {
    final replacement = DigitStudioEditorSession.openJson(studioJson);
    _session = replacement;
    _selectedNodeIds = const {};
    notifyListeners();
  }

  /// Selection is transient UI state and never creates a document revision.
  void setSelection(Iterable<String> nodeIds) {
    final validIds = _session.document.nodes.map((node) => node.id).toSet();
    final next = nodeIds.where(validIds.contains).toSet();
    if (setEquals(_selectedNodeIds, next)) return;
    _selectedNodeIds = Set.unmodifiable(next);
    notifyListeners();
  }

  void clearSelection() => setSelection(const []);

  void setMode(StudioMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }

  void setSnapToGrid(bool enabled) {
    if (_snapToGrid == enabled) return;
    _snapToGrid = enabled;
    notifyListeners();
  }

  void _pruneSelection() {
    final validIds = _session.document.nodes.map((node) => node.id).toSet();
    _selectedNodeIds = Set.unmodifiable(
      _selectedNodeIds.where(validIds.contains),
    );
  }
}

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/foundation.dart';

import '../domain/digit_schema.dart';
import '../domain/domain_preset.dart';
import 'digit_studio_document_adapter.dart';
import 'digit_studio_editor_session.dart';
import 'studio_state.dart';

/// Read-only UI projection of the session-backed Studio host.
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

  /// Compatibility projection for existing Studio presentation code.
  /// Mutations must be sent to the host, never written back to this schema.
  LayoutSchema get schema {
    final json = snapshot.toStudioJson();
    return LayoutSchema.fromJson(json.cast<String, dynamic>());
  }
}

/// Session-backed host boundary for the opt-in shared-editor route.
///
/// The controller owns the only active document history. Selection, mode and
/// snapping are transient UI state; Studio-only metadata remains in the
/// paired adapter sidecar.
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
  int _nodeIdCounter = 0;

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
  /// Pointer previews must not call this method.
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

  /// Adds one domain-palette element as a single Core document revision.
  ///
  /// Domain defaults are resolved by Studio; Core stores only stable identity,
  /// kind, label and spatial geometry.
  String addElement(ElementTypeDef type, LayoutPoint position) {
    _requireDesignMode();
    final schema = state.schema;
    final id = _nextNodeId(type.id);
    final grid = _snapToGrid ? schema.gridSize : 0.0;
    final left = grid > 0
        ? (position.x / grid).roundToDouble() * grid
        : position.x;
    final top = grid > 0
        ? (position.y / grid).roundToDouble() * grid
        : position.y;
    final next = _session.document.addNode(
      LayoutNode(
        id: id,
        kind: type.id,
        name: type.label,
        geometry: LayoutRect(
          left: left,
          top: top,
          width: type.defaultSize.width,
          height: type.defaultSize.depth,
        ).validated(),
      ),
    );
    commit(next, expectedRevision: _session.document.revision);
    setSelection([id]);
    return id;
  }

  /// Applies one inspector geometry edit through the shared Core model.
  void setNodeGeometry(String nodeId, LayoutRect geometry) {
    _requireDesignMode();
    final node = _session.document.nodeById(nodeId);
    if (node == null || node.isLocked) return;
    final next = _session.document.transformNodes({
      nodeId: LayoutNodeTransformPatch(geometry: geometry.validated()),
    });
    _commitIfChanged(next);
  }

  /// Applies an absolute rotation from the inspector as one history entry.
  void setNodeRotation(String nodeId, double rotationDegrees) {
    _requireDesignMode();
    final node = _session.document.nodeById(nodeId);
    if (node == null || node.isLocked) return;
    final next = _session.document.transformNodes({
      nodeId: LayoutNodeTransformPatch(
        transform: node.transform.copyWith(
          rotationDegrees: rotationDegrees,
        ).validated(),
      ),
    });
    _commitIfChanged(next);
  }

  /// Renames one node without changing its stable ID or domain binding.
  void renameNode(String nodeId, String name) {
    _requireDesignMode();
    final next = _session.document.renameNode(nodeId, name.trim());
    _commitIfChanged(next);
  }

  /// Updates design-time lock state; operational status remains sidecar data.
  void setNodeLocked(String nodeId, bool locked) {
    _requireDesignMode();
    final node = _session.document.nodeById(nodeId);
    if (node == null || node.isLocked == locked) return;
    _commitIfChanged(
      _session.document.updateNode(node.copyWith(isLocked: locked)),
    );
  }

  /// Deletes several nodes in one atomic revision.
  void removeNodes(Iterable<String> nodeIds) {
    _requireDesignMode();
    final ids = nodeIds.toSet();
    if (ids.isEmpty) return;
    _commitIfChanged(_session.document.removeNodes(ids));
  }

  /// Changes a node's Studio hierarchy parent as one paired history entry.
  ///
  /// Hierarchy metadata remains outside Core geometry, but undo/redo restores
  /// it atomically with every other design-time document change.
  void setNodeParent(String nodeId, String? parentId) {
    _requireDesignMode();
    final previous = _session.snapshot;
    final expectedRevision = _session.document.revision;
    final changed = _session.setParent(
      nodeId,
      parentId,
      expectedRevision: expectedRevision,
    );
    if (identical(changed, previous)) return;
    notifyListeners();
  }

  void _commitIfChanged(LayoutDocument next) {
    if (identical(next, _session.document) ||
        next.revision == _session.document.revision) {
      return;
    }
    commit(next, expectedRevision: _session.document.revision);
  }

  void _requireDesignMode() {
    if (_mode != StudioMode.design) {
      throw StateError(
        'Studio document edits are disabled in Operation Viewer mode.',
      );
    }
  }

  String _nextNodeId(String kind) {
    final existing = _session.document.nodes.map((node) => node.id).toSet();
    String candidate;
    do {
      _nodeIdCounter++;
      candidate =
          kind + '-' + _nodeIdCounter.toString().padLeft(4, '0');
    } while (existing.contains(candidate));
    return candidate;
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
    _nodeIdCounter = 0;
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

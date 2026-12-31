import 'dart:convert';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/foundation.dart';

import '../domain/digit_schema.dart';
import '../domain/domain_preset.dart';
import 'digit_studio_document_adapter.dart';
import 'digit_studio_editor_session.dart';
import 'studio_state.dart';

/// One domain-defined placement emitted by a Studio generator.
final class DigitStudioElementPlacement {
  const DigitStudioElementPlacement({
    required this.type,
    required this.position,
  });

  final ElementTypeDef type;
  final LayoutPoint position;
}

/// Flat, stable-order entry in the Studio layer panel.
final class DigitStudioLayerEntry {
  const DigitStudioLayerEntry({
    required this.id,
    required this.label,
    required this.parentId,
    required this.depth,
  });

  final String id;
  final String label;
  final String? parentId;
  final int depth;
}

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

/// Immutable persistence capture for one exact host document generation.
final class DigitStudioSaveSnapshot {
  DigitStudioSaveSnapshot._({
    required this.documentId,
    required this.revision,
    required this.generation,
    required Map<String, Object?> json,
  }) : _json = json;

  final String documentId;
  final int revision;
  final int generation;
  final Map<String, Object?> _json;

  /// Returns a detached JSON value suitable for a host-owned storage adapter.
  Map<String, Object?> toJson() =>
      (jsonDecode(jsonEncode(_json)) as Map).cast<String, Object?>();
}

/// Session-backed host boundary for the opt-in shared-editor route.
///
/// The controller owns the only active document history. Selection, mode and
/// snapping are transient UI state; Studio-only metadata remains in the
/// paired adapter sidecar.
final class DigitStudioHostController extends ChangeNotifier {
  DigitStudioHostController._(this._session) {
    _savedDocumentId = _session.document.id;
    _savedRevision = _session.document.revision;
  }

  factory DigitStudioHostController.openJson(
    Map<String, Object?> studioJson,
  ) =>
      DigitStudioHostController._(
        DigitStudioEditorSession.openJson(studioJson),
      );

  factory DigitStudioHostController.open(LayoutSchema schema) =>
      DigitStudioHostController._(DigitStudioEditorSession.open(schema));

  DigitStudioEditorSession _session;
  late String _savedDocumentId;
  late int _savedRevision;
  int _documentGeneration = 0;

  /// Whether the active paired document differs from the last acknowledged save.
  ///
  /// Revision comparison deliberately treats undo/redo as edits even when the
  /// visible geometry happens to return to an earlier value. Persistence hosts
  /// can compare serialized content separately if they need content addressing.
  bool get isDirty =>
      _session.document.id != _savedDocumentId ||
      _session.document.revision != _savedRevision;

  /// Captures the complete Studio payload for an asynchronous save.
  ///
  /// The capture includes a host generation as well as document identity and
  /// revision, so a late save cannot acknowledge a document that was replaced
  /// with another snapshot having the same ID and revision.
  DigitStudioSaveSnapshot captureSave() => DigitStudioSaveSnapshot._(
        documentId: _session.document.id,
        revision: _session.document.revision,
        generation: _documentGeneration,
        json: _session.toStudioJson(),
      );

  /// Convenience export for synchronous consumers. Async persistence should
  /// use [captureSave] and pass that same token to [markSaved].
  Map<String, Object?> exportJson() => captureSave().toJson();

  /// Acknowledges a successful save only for the exact captured host snapshot.
  ///
  /// Returns false if the document changed, was replaced, or advanced while
  /// the caller was saving. The current document then remains dirty.
  bool markSaved(DigitStudioSaveSnapshot saved) {
    if (saved.generation != _documentGeneration ||
        saved.documentId != _session.document.id ||
        saved.revision != _session.document.revision) {
      return false;
    }
    final wasDirty = isDirty;
    _savedDocumentId = saved.documentId;
    _savedRevision = saved.revision;
    if (wasDirty) notifyListeners();
    return true;
  }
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

  /// Flat layer projection in canonical document order.
  ///
  /// A missing legacy parent is treated as a root for presentation; its
  /// original persisted reference remains untouched in the sidecar.
  List<DigitStudioLayerEntry> get layerEntries {
    final raw = _session.snapshot.toStudioJson()['elements'];
    if (raw is! List) return const [];
    final parents = <String, String?>{};
    final labels = <String, String>{};
    for (final item in raw.whereType<Map>()) {
      final id = item['id'];
      if (id is! String) continue;
      parents[id] = item['parentId'] is String ? item['parentId'] as String : null;
      labels[id] = item['label'] is String ? item['label'] as String : id;
    }
    int depthOf(String id) {
      var depth = 0;
      var parent = parents[id];
      final visited = <String>{id};
      while (parent != null && parents.containsKey(parent) && visited.add(parent)) {
        depth++;
        parent = parents[parent];
      }
      return depth;
    }
    return List.unmodifiable(parents.keys.map((id) => DigitStudioLayerEntry(
      id: id,
      label: labels[id]!,
      parentId: parents[id],
      depth: depthOf(id),
    )));
  }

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
  String addElement(ElementTypeDef type, LayoutPoint position) =>
      addElements([
        DigitStudioElementPlacement(type: type, position: position),
      ]).single;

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

  /// Moves the current selection by one host-defined keyboard delta.
  ///
  /// All unlocked selected nodes are transformed in one Core transaction, so
  /// keyboard movement participates in the same paired undo/redo history as
  /// pointer gestures and inspector edits.
  void moveSelectedNodes({required double deltaX, required double deltaY}) {
    _requireDesignMode();
    if (!deltaX.isFinite || !deltaY.isFinite ||
        (deltaX == 0 && deltaY == 0)) {
      return;
    }
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final node in _session.document.nodes) {
      if (!_selectedNodeIds.contains(node.id) || node.isLocked) continue;
      patches[node.id] = LayoutNodeTransformPatch(
        geometry: LayoutRect(
          left: node.geometry.left + deltaX,
          top: node.geometry.top + deltaY,
          width: node.geometry.width,
          height: node.geometry.height,
        ).validated(),
      );
    }
    if (patches.isEmpty) return;
    _commitIfChanged(_session.document.transformNodes(patches));
  }

  /// Resizes all selected visible, unlocked nodes in one paired transaction.
  ///
  /// Deltas are applied to each node's authored width and height. Dimensions
  /// are clamped to one logical unit; the host creates one history entry for
  /// the complete selection.
  void resizeSelectedNodes({required double deltaWidth, required double deltaHeight}) {
    _requireDesignMode();
    if (!deltaWidth.isFinite || !deltaHeight.isFinite ||
        (deltaWidth == 0 && deltaHeight == 0)) {
      return;
    }
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final node in _session.document.nodes) {
      if (!_selectedNodeIds.contains(node.id) ||
          !node.isVisible ||
          node.isLocked) {
        continue;
      }
      final width = (node.geometry.width + deltaWidth)
          .clamp(1.0, double.infinity)
          .toDouble();
      final height = (node.geometry.height + deltaHeight)
          .clamp(1.0, double.infinity)
          .toDouble();
      if (width == node.geometry.width && height == node.geometry.height) {
        continue;
      }
      patches[node.id] = LayoutNodeTransformPatch(
        geometry: LayoutRect(
          left: node.geometry.left,
          top: node.geometry.top,
          width: width,
          height: height,
        ).validated(),
      );
    }
    if (patches.isEmpty) return;
    _commitIfChanged(_session.document.transformNodes(patches));
  }

  /// Rotates all selected visible, unlocked nodes by one shared delta.
  ///
  /// Each node rotates around its own authored pivot. The complete selection
  /// is committed atomically to the paired Core + Studio history.
  void rotateSelectedNodes({required double deltaDegrees}) {
    _requireDesignMode();
    if (!deltaDegrees.isFinite || deltaDegrees == 0) return;
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final node in _session.document.nodes) {
      if (!_selectedNodeIds.contains(node.id) ||
          !node.isVisible ||
          node.isLocked) {
        continue;
      }
      final rotation = ((node.transform.rotationDegrees + deltaDegrees) %
              360 +
          360) %
          360;
      if (rotation == node.transform.rotationDegrees) continue;
      patches[node.id] = LayoutNodeTransformPatch(
        transform: node.transform.copyWith(
          rotationDegrees: rotation,
        ).validated(),
      );
    }
    if (patches.isEmpty) return;
    _commitIfChanged(_session.document.transformNodes(patches));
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

  /// Groups selected nodes using Core's flat visual group identity.
  String groupNodes(Iterable<String> nodeIds) {
    _requireDesignMode();
    final ids = nodeIds.toSet();
    if (ids.length < 2) throw ArgumentError('A group requires at least two nodes.');
    final groupId = _nextGroupId();
    final next = _session.document.groupNodes(ids, groupId: groupId);
    _commitIfChanged(next);
    return groupId;
  }

  /// Removes group assignments for all selected group members.
  void ungroupNodes(Iterable<String> nodeIds) {
    _requireDesignMode();
    final groupIds = nodeIds
        .map(_session.document.nodeById)
        .whereType<LayoutNode>()
        .map((node) => node.groupId)
        .whereType<String>()
        .toSet();
    _commitIfChanged(_session.document.ungroupGroups(groupIds));
  }

  /// Duplicates selected nodes in document order as one undoable transaction.
  ///
  /// Business entity bindings and operational status are intentionally not
  /// copied. Parent links are remapped when the parent is also duplicated.
  List<String> duplicateNodes(
    Iterable<String> nodeIds, {
    double offsetX = 16,
    double offsetY = 16,
  }) {
    _requireDesignMode();
    final selected = nodeIds.toSet();
    final ordered = _session.document.nodes
        .where((node) => selected.contains(node.id))
        .toList(growable: false);
    if (ordered.isEmpty) return const [];
    if (ordered.any((node) => node.isLocked)) {
      throw StateError('Locked nodes cannot be duplicated.');
    }
    final idMap = <String, String>{
      for (final node in ordered) node.id: _nextNodeId(node.kind),
    };
    final raw = _session.snapshot.toStudioJson()['elements'];
    final parentById = <String, String?>{};
    if (raw is List) {
      for (final item in raw.whereType<Map>()) {
        if (item['id'] is String) {
          parentById[item['id'] as String] =
              item['parentId'] is String ? item['parentId'] as String : null;
        }
      }
    }
    final parentChanges = <String, String?>{};
    for (final entry in idMap.entries) {
      final parent = parentById[entry.key];
      parentChanges[entry.value] =
          parent == null ? null : idMap[parent] ?? parent;
    }
    final next = _session.document.duplicateNodes(
      idMap,
      offsetX: offsetX,
      offsetY: offsetY,
    );
    _session.commitWithParents(
      next,
      parentChanges,
      expectedRevision: _session.document.revision,
    );
    _selectedNodeIds = Set.unmodifiable(idMap.values);
    notifyListeners();
    return List.unmodifiable(idMap.values);
  }

  /// Deletes selected nodes and all Studio hierarchy descendants atomically.
  void removeNodesCascade(Iterable<String> nodeIds) {
    _requireDesignMode();
    final removeIds = nodeIds.toSet();
    if (removeIds.isEmpty) return;
    final raw = _session.snapshot.toStudioJson()['elements'];
    if (raw is List) {
      final parents = <String, String?>{};
      for (final item in raw.whereType<Map>()) {
        if (item['id'] is String) {
          parents[item['id'] as String] =
              item['parentId'] is String ? item['parentId'] as String : null;
        }
      }
      var changed = true;
      while (changed) {
        changed = false;
        for (final entry in parents.entries) {
          if (entry.value != null &&
              removeIds.contains(entry.value) &&
              removeIds.add(entry.key)) {
            changed = true;
          }
        }
      }
    }
    _commitIfChanged(_session.document.removeNodes(removeIds));
  }

  /// Reorders the full document in one Core revision and history entry.
  void reorderNodes(List<String> orderedNodeIds) {
    _requireDesignMode();
    _commitIfChanged(_session.document.reorderNodes(orderedNodeIds));
  }

  /// Commits a generated batch as one history entry.
  List<String> addElements(Iterable<DigitStudioElementPlacement> placements) {
    _requireDesignMode();
    final schema = state.schema;
    var next = _session.document;
    final inserted = <String>[];
    for (final placement in placements) {
      final type = placement.type;
      final id = _nextNodeId(type.id);
      final grid = _snapToGrid ? schema.gridSize : 0.0;
      final left = grid > 0
          ? (placement.position.x / grid).roundToDouble() * grid
          : placement.position.x;
      final top = grid > 0
          ? (placement.position.y / grid).roundToDouble() * grid
          : placement.position.y;
      next = next.addNode(LayoutNode(
        id: id,
        kind: type.id,
        name: type.label,
        geometry: LayoutRect(
          left: left,
          top: top,
          width: type.defaultSize.width,
          height: type.defaultSize.depth,
        ).validated(),
      ));
      inserted.add(id);
    }
    if (inserted.isEmpty) return const [];
    _commitIfChanged(next);
    setSelection(inserted);
    return List.unmodifiable(inserted);
  }

  /// Replaces the authored element set with a domain generator result.
  ///
  /// The generated Core nodes, Studio hierarchy and canvas dimensions are
  /// committed together as one paired history entry. Runtime status and
  /// business bindings are not copied from the previous layout.
  void applyGeneratedSchema(LayoutSchema generated) {
    _requireDesignMode();
    final currentSchema = state.schema;
    if (generated.id != document.id) {
      throw ArgumentError('Generated layouts must retain the active document ID.');
    }
    if (generated.domainType != currentSchema.domainType) {
      throw ArgumentError('A generator cannot change the active domain preset.');
    }
    if (generated.gridSize <= 0 ||
        generated.canvasSize.width <= 0 ||
        generated.canvasSize.depth <= 0) {
      throw ArgumentError('Generated canvas dimensions and grid must be positive.');
    }

    final nodes = generated.elements.map((element) {
      return LayoutNode(
        id: element.id,
        kind: element.typeId,
        name: element.label.isEmpty ? null : element.label,
        geometry: LayoutRect(
          left: element.position.x,
          top: element.position.y,
          width: element.size.width,
          height: element.size.depth,
        ).validated(),
        transform: DigitTransform(
          rotationDegrees: element.rotationDeg,
        ).validated(),
        isLocked: element.locked,
        properties: Map<String, Object?>.from(element.properties),
      );
    }).toList(growable: false);
    final parentIds = <String, String?>{
      for (final element in generated.elements) element.id: element.parentId,
    };
    final next = LayoutDocument(
      id: document.id,
      nodes: nodes,
      revision: document.revision + 1,
    );
    _session.commitGenerated(
      next: next,
      parentIds: parentIds,
      canvasSize: generated.canvasSize,
      gridSize: generated.gridSize,
      expectedRevision: document.revision,
    );
    _selectedNodeIds = const {};
    _nodeIdCounter = 0;
    notifyListeners();
  }

  String _nextGroupId() {
    final existing = _session.document.nodes
        .map((node) => node.groupId)
        .whereType<String>()
        .toSet();
    var index = 1;
    while (existing.contains('group-' + index.toString().padLeft(4, '0'))) {
      index++;
    }
    return 'group-' + index.toString().padLeft(4, '0');
  }

  /// Changes a node's Studio hierarchy parent as one paired history entry.
  ///
  /// Hierarchy metadata remains outside Core geometry, but undo/redo restores
  /// it atomically with every other design-time document change.
  void setNodeParent(String nodeId, String? parentId) =>
      setNodeParents({nodeId: parentId});

  /// Changes several parent links as one validated hierarchy transaction.
  void setNodeParents(Map<String, String?> parentIds) {
    _requireDesignMode();
    final previous = _session.snapshot;
    final changed = _session.setParents(
      parentIds,
      expectedRevision: _session.document.revision,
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
    _documentGeneration++;
    _savedDocumentId = replacement.document.id;
    _savedRevision = replacement.document.revision;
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

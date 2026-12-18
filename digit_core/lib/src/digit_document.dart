import 'dart:convert';
import 'dart:math' as math;

import 'geometry/layout_point.dart';
import 'geometry/layout_rect.dart';
import 'layout_transform.dart';

/// Immutable, domain-neutral node in a layout document.
///
/// [id] identifies the editor node only. [domainEntityId] is an optional
/// reference to a domain-owned entity and is never generated or changed by
/// duplicate/move/resize operations.
final class DigitNode {
  DigitNode({
    required this.id,
    required this.kind,
    required this.geometry,
    this.transform = const LayoutTransform(),
    this.kindVersion,
    this.domainEntityId,
    this.name,
    this.groupId,
    this.isVisible = true,
    this.isLocked = false,
    Map<String, Object?> properties = const {},
  }) : _properties = _copyJsonMap(properties) {
    _requireNonBlank(id, 'id');
    _requireNonBlank(kind, 'kind');
    if (kindVersion != null && kindVersion! < 1) {
      throw ArgumentError.value(kindVersion, 'kindVersion');
    }
    geometry.validated();
    transform.validated();
    if (domainEntityId != null) {
      _requireNonBlank(domainEntityId!, 'domainEntityId');
    }
    if (name != null) _requireNonBlank(name!, 'name');
    if (groupId != null) _requireNonBlank(groupId!, 'groupId');
  }

  final String id;
  final String kind;
  final int? kindVersion;
  final String? domainEntityId;
  /// Optional editor-facing label; never a business entity name source.
  final String? name;
  /// Optional flat visual group identifier; not a domain relationship.
  final String? groupId;
  /// Whether the node is rendered by the shared editor.
  final bool isVisible;
  /// Whether direct selection and geometry editing are disabled.
  final bool isLocked;
  final LayoutRect geometry;
  /// Rotation and normalized pivot; position/size remain in [geometry].
  final LayoutTransform transform;

  /// Four world-space corners after applying this node's rotation and pivot.
  List<LayoutPoint> get transformedCorners {
    final pivot = LayoutPoint(
      geometry.left + geometry.width * transform.pivotX,
      geometry.top + geometry.height * transform.pivotY,
    );
    final radians = (transform.rotationDegrees % 360) * math.pi / 180;
    final cosine = math.cos(radians);
    final sine = math.sin(radians);
    return List<LayoutPoint>.unmodifiable([
      LayoutPoint(geometry.left, geometry.top),
      LayoutPoint(geometry.right, geometry.top),
      LayoutPoint(geometry.right, geometry.bottom),
      LayoutPoint(geometry.left, geometry.bottom),
    ].map((point) {
      final dx = point.x - pivot.x;
      final dy = point.y - pivot.y;
      return LayoutPoint(
        pivot.x + dx * cosine - dy * sine,
        pivot.y + dx * sine + dy * cosine,
      );
    }));
  }

  /// Axis-aligned world-space bounds enclosing the rotated node.
  LayoutRect get visualBounds {
    final corners = transformedCorners;
    final left = corners.map((point) => point.x).reduce(_minDouble);
    final top = corners.map((point) => point.y).reduce(_minDouble);
    final right = corners.map((point) => point.x).reduce(_maxDouble);
    final bottom = corners.map((point) => point.y).reduce(_maxDouble);
    return LayoutRect(
      left: left,
      top: top,
      width: right - left,
      height: bottom - top,
    );
  }

  final Map<String, Object?> _properties;

  /// Opaque extension-owned properties, returned as a defensive copy.
  Map<String, Object?> get properties => _copyJsonMap(_properties);

  LayoutNode copyWith({
    String? kind,
    int? kindVersion,
    String? domainEntityId,
    String? name,
    String? groupId,
    bool clearGroupId = false,
    bool? isVisible,
    bool? isLocked,
    LayoutRect? geometry,
    LayoutTransform? transform,
    Map<String, Object?>? properties,
  }) =>
      LayoutNode(
        id: id,
        kind: kind ?? this.kind,
        kindVersion: kindVersion ?? this.kindVersion,
        domainEntityId: domainEntityId ?? this.domainEntityId,
        name: name ?? this.name,
        groupId: clearGroupId ? null : groupId ?? this.groupId,
        isVisible: isVisible ?? this.isVisible,
        isLocked: isLocked ?? this.isLocked,
        geometry: geometry ?? this.geometry,
        transform: transform ?? this.transform,
        properties: properties ?? _properties,
      );

  /// Duplicates visual configuration with a new ID and no entity binding.
  LayoutNode duplicateAs(
    String newId, {
    double offsetX = 0,
    double offsetY = 0,
  }) =>
      LayoutNode(
        id: newId,
        kind: kind,
        kindVersion: kindVersion,
        name: name,
        // A duplicated visual node must not silently duplicate a business
        // entity reference. The host may explicitly bind a new entity later.
        isVisible: true,
        isLocked: false,
        geometry: LayoutRect(
          left: geometry.left + offsetX,
          top: geometry.top + offsetY,
          width: geometry.width,
          height: geometry.height,
        ).validated(),
        transform: transform,
        properties: _properties,
      );

  @override
  bool operator ==(Object other) =>
      other is LayoutNode &&
      other.id == id &&
      other.kind == kind &&
      other.kindVersion == kindVersion &&
      other.domainEntityId == domainEntityId &&
      other.name == name &&
      other.groupId == groupId &&
      other.isVisible == isVisible &&
      other.isLocked == isLocked &&
      other.geometry == geometry &&
      other.transform == transform &&
      jsonEncode(other._properties) == jsonEncode(_properties);

  @override
  int get hashCode => Object.hash(
        id,
        kind,
        kindVersion,
        domainEntityId,
        name,
        groupId,
        isVisible,
        isLocked,
        geometry,
        transform,
        jsonEncode(_properties),
      );
}

/// Optional atomic transform patch for one node in [LayoutDocument.transformNodes].
final class DigitNodeTransformPatch {
  const DigitNodeTransformPatch({this.geometry, this.transform})
      : assert(geometry != null || transform != null);

  final LayoutRect? geometry;
  final LayoutTransform? transform;
}

/// Immutable layout document with stable node identity and monotonic revision.
///
/// This is an in-memory editing contract, not a persistence schema. Hosts own
/// serialization, authorization, concurrency and durable revision checks.
final class DigitDocument {
  DigitDocument({
    required this.id,
    required Iterable<LayoutNode> nodes,
    this.revision = 0,
  }) : nodes = List.unmodifiable(nodes) {
    _requireNonBlank(id, 'id');
    if (revision < 0) throw ArgumentError.value(revision, 'revision');
    _validateUniqueIds(this.nodes);
  }

  final String id;
  final int revision;
  final List<LayoutNode> nodes;

  LayoutNode? nodeById(String nodeId) {
    for (final node in nodes) {
      if (node.id == nodeId) return node;
    }
    return null;
  }

  LayoutDocument addNode(LayoutNode node, {int? atIndex}) {
    if (nodeById(node.id) != null) {
      throw ArgumentError.value(node.id, 'node.id', 'Node ID already exists.');
    }
    final next = [...nodes];
    final index = atIndex ?? next.length;
    if (index < 0 || index > next.length) {
      throw RangeError.range(index, 0, next.length, 'atIndex');
    }
    next.insert(index, node);
    return _next(next);
  }

  /// Applies transform values to several nodes as one immutable revision.
  ///
  /// Geometry (position and size) and rotation/pivot are updated together.
  /// The map must be non-empty and every key must identify an existing node.
  LayoutDocument transformNodes(Map<String, LayoutNodeTransformPatch> patches) {
    if (patches.isEmpty) return this;
    final knownIds = nodes.map((node) => node.id).toSet();
    if (!knownIds.containsAll(patches.keys)) {
      throw ArgumentError('All transformed node IDs must belong to this document.');
    }
    var changed = false;
    final next = nodes.map((node) {
      final patch = patches[node.id];
      if (patch == null) return node;
      final geometry = patch.geometry ?? node.geometry;
      final transform = patch.transform ?? node.transform;
      if (geometry == node.geometry && transform == node.transform) return node;
      changed = true;
      return node.copyWith(geometry: geometry, transform: transform);
    }).toList(growable: false);
    return changed ? _next(next) : this;
  }

  /// Rotates nodes around one shared world-space pivot as one revision.
  ///
  /// When [pivot] is omitted, the center of the selected nodes' visual bounds
  /// is used. Each node keeps its own normalized local pivot and receives the
  /// same angular delta; node pivot positions orbit the shared group pivot.
  LayoutDocument rotateNodes(
    Iterable<String> nodeIds,
    double deltaDegrees, {
    LayoutPoint? pivot,
  }) {
    if (!deltaDegrees.isFinite) {
      throw ArgumentError.value(deltaDegrees, 'deltaDegrees');
    }
    final ids = nodeIds.toSet();
    if (ids.isEmpty || deltaDegrees == 0) return this;
    final selected = nodes.where((node) => ids.contains(node.id)).toList();
    if (selected.length != ids.length) {
      throw ArgumentError('All rotated node IDs must belong to this document.');
    }
    final bounds = _visualBounds(selected);
    final center = pivot ?? LayoutPoint(
      bounds.left + bounds.width / 2,
      bounds.top + bounds.height / 2,
    );
    center.validated();
    final radians = (deltaDegrees % 360) * math.pi / 180;
    final cosine = math.cos(radians);
    final sine = math.sin(radians);
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final node in selected) {
      final rect = node.geometry;
      final localPivot = LayoutPoint(
        rect.left + rect.width * node.transform.pivotX,
        rect.top + rect.height * node.transform.pivotY,
      );
      final dx = localPivot.x - center.x;
      final dy = localPivot.y - center.y;
      final rotatedPivot = LayoutPoint(
        center.x + dx * cosine - dy * sine,
        center.y + dx * sine + dy * cosine,
      );
      patches[node.id] = LayoutNodeTransformPatch(
        geometry: LayoutRect(
          left: rotatedPivot.x - rect.width * node.transform.pivotX,
          top: rotatedPivot.y - rect.height * node.transform.pivotY,
          width: rect.width,
          height: rect.height,
        ).validated(),
        transform: node.transform.copyWith(
          rotationDegrees: node.transform.rotationDegrees + deltaDegrees,
        ).validated(),
      );
    }
    return transformNodes(patches);
  }

  LayoutDocument updateNode(LayoutNode node) {
    final index = nodes.indexWhere((item) => item.id == node.id);
    if (index < 0) throw StateError('Unknown layout node: ${node.id}');
    final next = [...nodes]..[index] = node;
    return _next(next);
  }

  LayoutDocument renameNode(String nodeId, String name) {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    final node = nodeById(nodeId);
    if (node == null) throw StateError('Unknown layout node: $nodeId');
    if (node.name == name) return this;
    return updateNode(node.copyWith(name: name));
  }

  /// Assigns selected nodes to one flat editor-only group atomically.
  LayoutDocument groupNodes(Iterable<String> nodeIds, {required String groupId}) {
    _requireNonBlank(groupId, 'groupId');
    final ids = nodeIds.toSet();
    if (ids.length < 2) throw ArgumentError('A group requires at least two nodes.');
    if (!nodes.map((node) => node.id).toSet().containsAll(ids)) {
      throw ArgumentError('All grouped node IDs must belong to this document.');
    }
    final existingMembers = nodes.where((node) => node.groupId == groupId).map((node) => node.id).toSet();
    if (existingMembers.isNotEmpty && !existingMembers.containsAll(ids)) {
      throw ArgumentError.value(groupId, 'groupId', 'Group ID is already in use.');
    }
    if (nodes.where((node) => ids.contains(node.id)).every((node) => node.groupId == groupId)) return this;
    return _next(nodes.map((node) => ids.contains(node.id)
        ? node.copyWith(groupId: groupId) : node).toList());
  }

  /// Removes a flat editor-only group from all of its member nodes.
  LayoutDocument ungroupNodes(String groupId) => ungroupGroups([groupId]);

  /// Ungroups several flat editor groups in one atomic revision.
  LayoutDocument ungroupGroups(Iterable<String> groupIds) {
    final ids = groupIds.toSet();
    if (ids.isEmpty || !nodes.any((node) => ids.contains(node.groupId))) {
      return this;
    }
    return _next(nodes.map((node) => ids.contains(node.groupId)
        ? node.copyWith(clearGroupId: true) : node).toList());
  }

  /// Removes a set of nodes in one immutable revision.
  LayoutDocument removeNodes(Iterable<String> nodeIds) {
    final ids = nodeIds.toSet();
    if (ids.isEmpty) return this;
    if (!nodes.map((node) => node.id).toSet().containsAll(ids)) {
      throw ArgumentError('All removed node IDs must belong to this document.');
    }
    return _next(nodes.where((node) => !ids.contains(node.id)).toList());
  }

  /// Duplicates a set of nodes in one revision, preserving input order.
  /// New IDs must be unique and must not collide with existing node IDs.
  LayoutDocument duplicateNodes(
    Map<String, String> newIds, {
    double offsetX = 16,
    double offsetY = 16,
  }) {
    if (newIds.isEmpty) return this;
    final sourceIds = newIds.keys.toSet();
    if (!nodes.map((node) => node.id).toSet().containsAll(sourceIds)) {
      throw ArgumentError('All duplicated node IDs must belong to this document.');
    }
    final targetIds = newIds.values.toSet();
    if (targetIds.length != newIds.length ||
        targetIds.any((id) => id.trim().isEmpty || nodeById(id) != null)) {
      throw ArgumentError('New node IDs must be nonblank, unique and unused.');
    }
    final copies = nodes
        .where((node) => sourceIds.contains(node.id))
        .map((node) => node.duplicateAs(newIds[node.id]!, offsetX: offsetX, offsetY: offsetY));
    return _next([...nodes, ...copies]);
  }

  LayoutDocument removeNode(String nodeId) {
    final index = nodes.indexWhere((item) => item.id == nodeId);
    if (index < 0) throw StateError('Unknown layout node: $nodeId');
    final next = [...nodes]..removeAt(index);
    return _next(next);
  }

  /// Duplicates visual configuration with a new editor ID and no entity link.
  LayoutDocument duplicateNode(
    String nodeId, {
    required String newNodeId,
    double offsetX = 0,
    double offsetY = 0,
    int? atIndex,
  }) {
    final original = nodeById(nodeId);
    if (original == null) throw StateError('Unknown layout node: $nodeId');
    return addNode(
      original.duplicateAs(newNodeId, offsetX: offsetX, offsetY: offsetY),
      atIndex: atIndex,
    );
  }

  /// Reorders every node in one atomic operation.
  ///
  /// [orderedNodeIds] must contain each current node ID exactly once.
  LayoutDocument reorderNodes(List<String> orderedNodeIds) {
    if (orderedNodeIds.length != nodes.length ||
        orderedNodeIds.toSet().length != nodes.length ||
        !orderedNodeIds.toSet().containsAll(nodes.map((node) => node.id))) {
      throw ArgumentError.value(orderedNodeIds, 'orderedNodeIds',
          'Must be an exact permutation of the document node IDs.');
    }
    final next = orderedNodeIds.map((id) => nodeById(id)!).toList();
    for (var index = 0; index < next.length; index++) {
      if (next[index].id != nodes[index].id) return _next(next);
    }
    return this;
  }

  LayoutDocument reorderNode(String nodeId, int toIndex) {
    final fromIndex = nodes.indexWhere((item) => item.id == nodeId);
    if (fromIndex < 0) throw StateError('Unknown layout node: $nodeId');
    if (toIndex < 0 || toIndex >= nodes.length) {
      throw RangeError.range(toIndex, 0, nodes.length - 1, 'toIndex');
    }
    if (fromIndex == toIndex) return this;
    final next = [...nodes];
    final moved = next.removeAt(fromIndex);
    next.insert(toIndex, moved);
    return _next(next);
  }

  LayoutDocument _next(List<LayoutNode> nextNodes) => LayoutDocument._(
        id: id,
        revision: revision + 1,
        nodes: nextNodes,
      );

  LayoutDocument _restoredAt(int nextRevision) => LayoutDocument._(
        id: id,
        revision: nextRevision,
        nodes: nodes,
      );

  LayoutDocument._({
    required this.id,
    required this.revision,
    required this.nodes,
  }) {
    _validateUniqueIds(nodes);
  }
}

/// Snapshot-based local undo/redo boundary for one editor session.
///
/// Revisions always increase, including undo and redo. This is not a durable
/// audit log, cross-device history, or collaborative conflict-resolution
/// protocol.
final class DigitDocumentHistory {
  DigitDocumentHistory(DigitDocument initial) : _current = initial;

  LayoutDocument _current;
  final List<LayoutDocument> _undo = [];
  final List<LayoutDocument> _redo = [];

  LayoutDocument get current => _current;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Commits one atomic document operation as a single undo step.
  LayoutDocument commit(LayoutDocument next) {
    if (next.id != _current.id) {
      throw ArgumentError('Cannot commit a different layout document.');
    }
    if (next.revision <= _current.revision) {
      throw ArgumentError('Committed document revision must increase.');
    }
    _undo.add(_current);
    _redo.clear();
    _current = next;
    return _current;
  }

  /// Commits a multi-node transform as one undoable history entry.
  ///
  /// No-op patches do not create an empty history entry.
  LayoutDocument commitTransforms(
    Map<String, LayoutNodeTransformPatch> patches,
  ) {
    final next = _current.transformNodes(patches);
    if (identical(next, _current)) return _current;
    return commit(next);
  }

  /// Commits a group rotation as one undoable history operation.
  LayoutDocument commitRotation(
    Iterable<String> nodeIds,
    double deltaDegrees, {
    LayoutPoint? pivot,
  }) {
    final next = _current.rotateNodes(
      nodeIds,
      deltaDegrees,
      pivot: pivot,
    );
    if (identical(next, _current)) return _current;
    return commit(next);
  }

  LayoutDocument undo() {
    if (!canUndo) return _current;
    _redo.add(_current);
    _current = _undo.removeLast()._restoredAt(_current.revision + 1);
    return _current;
  }

  LayoutDocument redo() {
    if (!canRedo) return _current;
    _undo.add(_current);
    _current = _redo.removeLast()._restoredAt(_current.revision + 1);
    return _current;
  }
}

LayoutRect _visualBounds(List<LayoutNode> nodes) {
  final bounds = nodes.map((node) => node.visualBounds).toList();
  final left = bounds.map((rect) => rect.left).reduce(_minDouble);
  final top = bounds.map((rect) => rect.top).reduce(_minDouble);
  final right = bounds.map((rect) => rect.right).reduce(_maxDouble);
  final bottom = bounds.map((rect) => rect.bottom).reduce(_maxDouble);
  return LayoutRect(
    left: left,
    top: top,
    width: right - left,
    height: bottom - top,
  );
}

void _validateUniqueIds(List<LayoutNode> nodes) {
  final ids = <String>{};
  for (final node in nodes) {
    if (!ids.add(node.id)) {
      throw ArgumentError.value(node.id, 'nodes', 'Node IDs must be unique.');
    }
  }
}

void _requireNonBlank(String value, String name) {
  if (value.trim().isEmpty) throw ArgumentError.value(value, name);
}

Map<String, Object?> _copyJsonMap(Map<String, Object?> source) =>
    (jsonDecode(jsonEncode(source)) as Map).cast<String, Object?>();


double _minDouble(double a, double b) => a < b ? a : b;
double _maxDouble(double a, double b) => a > b ? a : b;

/// Backward-compatible names retained for existing Digit package consumers.
typedef LayoutNode = DigitNode;
typedef LayoutNodeTransformPatch = DigitNodeTransformPatch;
typedef LayoutDocument = DigitDocument;
typedef LayoutDocumentHistory = DigitDocumentHistory;

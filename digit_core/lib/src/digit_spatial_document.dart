import 'dart:convert';
import 'dart:math' as math;

import 'digit_document.dart';
import 'digit_spatial_geometry.dart';

/// The coordinate convention used by Digit spatial documents.
const digitSpatialAxisConvention = 'right-handed-x-east-y-north-z-up';

/// Explicit coordinate-frame identity and linear unit for a spatial document.
///
/// Core never assumes metres: [unit] is a stable, nonblank unit identifier
/// chosen by the document author/host (for example `m`, `mm`, `ft`, or
/// `logical`). The axis convention is fixed for this schema version.
final class DigitSpatialCoordinateFrame {
  DigitSpatialCoordinateFrame({
    required this.id,
    required this.unit,
    this.axisConvention = digitSpatialAxisConvention,
  }) {
    if (id.trim().isEmpty) throw ArgumentError.value(id, 'id');
    if (unit.trim().isEmpty) throw ArgumentError.value(unit, 'unit');
    if (axisConvention != digitSpatialAxisConvention) {
      throw ArgumentError.value(axisConvention, 'axisConvention');
    }
  }

  final String id;
  final String unit;
  final String axisConvention;

  @override
  bool operator ==(Object other) =>
      other is DigitSpatialCoordinateFrame &&
      other.id == id &&
      other.unit == unit &&
      other.axisConvention == axisConvention;

  @override
  int get hashCode => Object.hash(id, unit, axisConvention);
}

/// A renderer-neutral spatial node with one authoritative local TRS geometry.
final class DigitSpatialNode {
  DigitSpatialNode({
    required this.id,
    required this.kind,
    required this.geometry,
    this.parentId,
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
    if (parentId != null) _requireNonBlank(parentId!, 'parentId');
    if (domainEntityId != null)
      _requireNonBlank(domainEntityId!, 'domainEntityId');
    if (name != null) _requireNonBlank(name!, 'name');
    if (groupId != null) _requireNonBlank(groupId!, 'groupId');
    geometry.validated();
  }

  final String id;
  final String kind;
  final int? kindVersion;
  final String? domainEntityId;
  final String? name;

  /// Flat visual grouping remains independent from [parentId].
  final String? groupId;
  final bool isVisible;
  final bool isLocked;
  final String? parentId;
  final DigitSpatialGeometry geometry;

  final Map<String, Object?> _properties;
  Map<String, Object?> get properties => _copyJsonMap(_properties);

  @override
  bool operator ==(Object other) =>
      other is DigitSpatialNode &&
      other.id == id &&
      other.kind == kind &&
      other.kindVersion == kindVersion &&
      other.domainEntityId == domainEntityId &&
      other.name == name &&
      other.groupId == groupId &&
      other.isVisible == isVisible &&
      other.isLocked == isLocked &&
      other.parentId == parentId &&
      other.geometry == geometry &&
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
    parentId,
    geometry,
    jsonEncode(_properties),
  );
}

/// Immutable schema-v2 spatial document.
///
/// Construction validates unique node IDs, parent references, self-parenting
/// and cycles. It intentionally does not own editor selection or view state.
final class DigitSpatialDocument {
  DigitSpatialDocument({
    required this.id,
    required this.coordinateFrame,
    required Iterable<DigitSpatialNode> nodes,
  }) : nodes = List.unmodifiable(nodes) {
    _requireNonBlank(id, 'id');
    _validateGraph(this.nodes);
  }

  final String id;
  final DigitSpatialCoordinateFrame coordinateFrame;
  final List<DigitSpatialNode> nodes;

  DigitSpatialNode? nodeById(String nodeId) {
    for (final node in nodes) {
      if (node.id == nodeId) return node;
    }
    return null;
  }

  /// Returns the node's local-to-world affine matrix.
  ///
  /// Matrices are row-major and multiply column vectors:
  /// `world = parentWorld * local`. Local TRS applies scale, rotation,
  /// then translation. The result may contain shear even though each local
  /// node is represented by TRS; callers must not decompose it lossily.
  DigitMatrix4 worldMatrixFor(String nodeId) {
    final byId = {for (final node in nodes) node.id: node};
    final node = byId[nodeId];
    if (node == null) throw StateError('Unknown spatial node: $nodeId');
    final chain = <DigitSpatialNode>[];
    var current = node;
    while (true) {
      chain.add(current);
      final parentId = current.parentId;
      if (parentId == null) break;
      current = byId[parentId]!;
    }
    var result = DigitMatrix4.identity;
    for (final item in chain.reversed) {
      result = result * DigitMatrix4.fromTransform(item.geometry.transform);
    }
    return result;
  }

  /// Returns a new document with a batch of parent changes applied atomically.
  ///
  /// The complete target graph is validated before a new snapshot is returned.
  /// In [DigitSpatialReparentMode.preserveLocal], local TRS values are unchanged.
  /// In [DigitSpatialReparentMode.preserveWorld], each moved node retains its
  /// previous world matrix; the resulting local matrix must be representable
  /// as positive-scale TRS without shear or reflection, otherwise the whole
  /// operation is rejected.
  DigitSpatialDocument reparentNodes(
    Map<String, String?> parentIds, {
    DigitSpatialReparentMode mode = DigitSpatialReparentMode.preserveLocal,
    double tolerance = 1e-9,
  }) {
    if (!tolerance.isFinite || tolerance < 0) {
      throw ArgumentError.value(tolerance, 'tolerance');
    }
    if (parentIds.isEmpty) return this;
    final byId = {for (final node in nodes) node.id: node};
    for (final entry in parentIds.entries) {
      if (!byId.containsKey(entry.key)) {
        throw ArgumentError('Unknown node to reparent: "${entry.key}".');
      }
      if (entry.value != null && !byId.containsKey(entry.value)) {
        throw ArgumentError('Unknown target parent: "${entry.value}".');
      }
      if (entry.key == entry.value) {
        throw ArgumentError('A spatial node cannot be its own parent.');
      }
    }

    final targetNodes = nodes
        .map((node) {
          if (!parentIds.containsKey(node.id)) return node;
          return _copySpatialNode(
            node,
            parentId: parentIds[node.id],
            replaceParent: true,
          );
        })
        .toList(growable: false);

    // Constructing this candidate validates the final graph independent of
    // map iteration order. No partially changed document can escape.
    final candidate = DigitSpatialDocument(
      id: id,
      coordinateFrame: coordinateFrame,
      nodes: targetNodes,
    );
    if (mode == DigitSpatialReparentMode.preserveLocal) return candidate;

    final worldById = <String, DigitMatrix4>{
      for (final nodeId in parentIds.keys) nodeId: worldMatrixFor(nodeId),
    };
    final adjusted = candidate.nodes
        .map((node) {
          if (!parentIds.containsKey(node.id)) return node;
          final oldWorld = worldById[node.id]!;
          final parentId = node.parentId;
          final parentWorld = parentId == null
              ? DigitMatrix4.identity
              : worldMatrixFor(parentId);
          final local = parentWorld.inverse(tolerance: tolerance) * oldWorld;
          final transform = local.toSpatialTransform(tolerance: tolerance);
          final geometry = DigitSpatialGeometry(
            footprintWidth: node.geometry.footprintWidth,
            footprintDepth: node.geometry.footprintDepth,
            height: node.geometry.height,
            capability: node.geometry.capability,
            transform: transform,
          );
          return _copySpatialNode(node, geometry: geometry);
        })
        .toList(growable: false);

    return DigitSpatialDocument(
      id: id,
      coordinateFrame: coordinateFrame,
      nodes: adjusted,
    );
  }

  /// Returns a new document after deleting the requested nodes atomically.
  ///
  /// [DigitSpatialDeleteMode.rejectIfChildren] rejects removal when a surviving
  /// node still references a removed parent. [cascade] also removes every
  /// descendant of each requested node.
  DigitSpatialDocument removeNodes(
    Set<String> nodeIds, {
    required DigitSpatialDeleteMode mode,
  }) {
    if (nodeIds.isEmpty) return this;
    final byId = {for (final node in nodes) node.id: node};
    for (final nodeId in nodeIds) {
      if (!byId.containsKey(nodeId)) {
        throw ArgumentError('Unknown spatial node to remove: "$nodeId".');
      }
    }

    final removedIds = <String>{...nodeIds};
    if (mode == DigitSpatialDeleteMode.cascade) {
      var changed = true;
      while (changed) {
        changed = false;
        for (final node in nodes) {
          if (node.parentId != null &&
              removedIds.contains(node.parentId) &&
              removedIds.add(node.id)) {
            changed = true;
          }
        }
      }
    } else {
      for (final node in nodes) {
        if (node.parentId != null &&
            removedIds.contains(node.parentId) &&
            !removedIds.contains(node.id)) {
          throw StateError(
            'Cannot remove a spatial parent while child "${node.id}" remains.',
          );
        }
      }
    }

    return DigitSpatialDocument(
      id: id,
      coordinateFrame: coordinateFrame,
      nodes: nodes.where((node) => !removedIds.contains(node.id)),
    );
  }

  /// Duplicates selected hierarchy roots and their descendants.
  ///
  /// IDs are supplied by [createId], keeping Core deterministic and leaving
  /// identity policy to the host. A selected node whose parent is not selected
  /// becomes a root unless [parentId] is supplied. Internal parent links are
  /// remapped. Domain-entity bindings are cleared by default.
  DigitSpatialDuplicateResult duplicateSubtrees(
    Set<String> nodeIds, {
    required String Function(String sourceId) createId,
    String? parentId,
    bool preserveDomainEntityIds = false,
  }) {
    if (nodeIds.isEmpty) {
      throw ArgumentError.value(
        nodeIds,
        'nodeIds',
        'Select at least one node.',
      );
    }
    final byId = {for (final node in nodes) node.id: node};
    for (final nodeId in nodeIds) {
      if (!byId.containsKey(nodeId)) {
        throw ArgumentError('Unknown spatial node to duplicate: "$nodeId".');
      }
    }
    if (parentId != null && !byId.containsKey(parentId)) {
      throw ArgumentError('Unknown destination parent: "$parentId".');
    }

    // Remove selected descendants from the root set; their subtree is already
    // included by the selected ancestor.
    final roots = nodeIds.where((nodeId) {
      var ancestorId = byId[nodeId]!.parentId;
      while (ancestorId != null) {
        if (nodeIds.contains(ancestorId)) return false;
        ancestorId = byId[ancestorId]!.parentId;
      }
      return true;
    }).toSet();

    final includedIds = <String>{...roots};
    var changed = true;
    while (changed) {
      changed = false;
      for (final node in nodes) {
        if (node.parentId != null &&
            includedIds.contains(node.parentId) &&
            includedIds.add(node.id)) {
          changed = true;
        }
      }
    }
    if (parentId != null && includedIds.contains(parentId)) {
      throw ArgumentError('A duplicated subtree cannot be parented to itself.');
    }

    final idMap = <String, String>{};
    final allocated = <String>{};
    for (final node in nodes) {
      if (!includedIds.contains(node.id)) continue;
      final newId = createId(node.id);
      _requireNonBlank(newId, 'generated node ID');
      if (byId.containsKey(newId) || !allocated.add(newId)) {
        throw ArgumentError(
          'Generated spatial node ID is not unique: "$newId".',
        );
      }
      idMap[node.id] = newId;
    }

    final duplicates = <DigitSpatialNode>[];
    for (final node in nodes) {
      if (!includedIds.contains(node.id)) continue;
      final copiedParent =
          idMap[node.parentId] ?? (roots.contains(node.id) ? parentId : null);
      duplicates.add(
        DigitSpatialNode(
          id: idMap[node.id]!,
          kind: node.kind,
          kindVersion: node.kindVersion,
          domainEntityId: preserveDomainEntityIds ? node.domainEntityId : null,
          name: node.name,
          groupId: node.groupId,
          isVisible: node.isVisible,
          isLocked: node.isLocked,
          parentId: copiedParent,
          geometry: node.geometry,
          properties: node.properties,
        ),
      );
    }

    final document = DigitSpatialDocument(
      id: id,
      coordinateFrame: coordinateFrame,
      nodes: [...nodes, ...duplicates],
    );
    return DigitSpatialDuplicateResult(document: document, idMap: idMap);
  }

  static void _validateGraph(List<DigitSpatialNode> nodes) {
    final byId = <String, DigitSpatialNode>{};
    for (final node in nodes) {
      if (byId.containsKey(node.id)) {
        throw ArgumentError('Duplicate spatial node ID "${node.id}".');
      }
      byId[node.id] = node;
    }
    for (final node in nodes) {
      final parentId = node.parentId;
      if (parentId == null) continue;
      if (parentId == node.id) {
        throw ArgumentError('A spatial node cannot be its own parent.');
      }
      if (!byId.containsKey(parentId)) {
        throw ArgumentError(
          'Unknown parent "$parentId" for node "${node.id}".',
        );
      }
    }
    final complete = <String>{};
    for (final node in nodes) {
      if (complete.contains(node.id)) continue;
      final path = <String>{};
      var current = node;
      while (true) {
        if (complete.contains(current.id)) break;
        if (!path.add(current.id)) {
          throw ArgumentError('Spatial hierarchy contains a parent cycle.');
        }
        final parentId = current.parentId;
        if (parentId == null) break;
        current = byId[parentId]!;
      }
      complete.addAll(path);
    }
  }
}

DigitSpatialNode _copySpatialNode(
  DigitSpatialNode node, {
  String? parentId,
  bool replaceParent = false,
  DigitSpatialGeometry? geometry,
}) => DigitSpatialNode(
  id: node.id,
  kind: node.kind,
  kindVersion: node.kindVersion,
  domainEntityId: node.domainEntityId,
  name: node.name,
  groupId: node.groupId,
  isVisible: node.isVisible,
  isLocked: node.isLocked,
  parentId: replaceParent ? parentId : node.parentId,
  geometry: geometry ?? node.geometry,
  properties: node.properties,
);

/// Explicit behavior when deleting spatial hierarchy nodes.
enum DigitSpatialDeleteMode {
  /// Reject a deletion if it would leave a child with a missing parent.
  rejectIfChildren,

  /// Delete the selected nodes and every descendant.
  cascade,
}

/// Immutable result of a subtree duplication, including source-to-copy IDs.
final class DigitSpatialDuplicateResult {
  DigitSpatialDuplicateResult({
    required this.document,
    required Map<String, String> idMap,
  }) : idMap = Map.unmodifiable(idMap);

  final DigitSpatialDocument document;
  final Map<String, String> idMap;
}

/// Policy for preserving a node's transform when changing its parent.
enum DigitSpatialReparentMode {
  /// Keep the exact local TRS values; world placement may change.
  preserveLocal,

  /// Keep the previous world affine matrix, rejecting shear/reflection.
  preserveWorld,
}

/// A finite 4×4 affine matrix using row-major storage and column vectors.
final class DigitMatrix4 {
  DigitMatrix4(List<double> values) : values = List.unmodifiable(values) {
    if (values.length != 16 || values.any((value) => !value.isFinite)) {
      throw ArgumentError.value(values, 'values', 'Expected 16 finite values.');
    }
  }

  static final identity = DigitMatrix4([
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ]);

  final List<double> values;

  factory DigitMatrix4.fromTransform(DigitSpatialTransform transform) {
    transform.validated();
    final q = transform.rotation;
    final x2 = q.x * q.x;
    final y2 = q.y * q.y;
    final z2 = q.z * q.z;
    final xy = q.x * q.y;
    final xz = q.x * q.z;
    final yz = q.y * q.z;
    final wx = q.w * q.x;
    final wy = q.w * q.y;
    final wz = q.w * q.z;
    final sx = transform.scale.x;
    final sy = transform.scale.y;
    final sz = transform.scale.z;
    final t = transform.translation;
    return DigitMatrix4([
      (1 - 2 * (y2 + z2)) * sx,
      (2 * (xy - wz)) * sy,
      (2 * (xz + wy)) * sz,
      t.x,
      (2 * (xy + wz)) * sx,
      (1 - 2 * (x2 + z2)) * sy,
      (2 * (yz - wx)) * sz,
      t.y,
      (2 * (xz - wy)) * sx,
      (2 * (yz + wx)) * sy,
      (1 - 2 * (x2 + y2)) * sz,
      t.z,
      0,
      0,
      0,
      1,
    ]);
  }

  DigitMatrix4 operator *(DigitMatrix4 other) {
    final output = List<double>.filled(16, 0);
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 4; column++) {
        for (var k = 0; k < 4; k++) {
          output[row * 4 + column] +=
              values[row * 4 + k] * other.values[k * 4 + column];
        }
      }
    }
    return DigitMatrix4(output);
  }

  /// Computes a general inverse with pivoting; singular matrices are rejected.
  DigitMatrix4 inverse({double tolerance = 1e-12}) {
    if (!tolerance.isFinite || tolerance < 0) {
      throw ArgumentError.value(tolerance, 'tolerance');
    }
    final augmented = List.generate(
      4,
      (row) => [
        ...values.sublist(row * 4, row * 4 + 4),
        for (var column = 0; column < 4; column++) row == column ? 1.0 : 0.0,
      ],
    );
    for (var column = 0; column < 4; column++) {
      var pivot = column;
      for (var row = column + 1; row < 4; row++) {
        if (augmented[row][column].abs() > augmented[pivot][column].abs()) {
          pivot = row;
        }
      }
      final divisor = augmented[pivot][column];
      if (!divisor.isFinite || divisor.abs() <= tolerance) {
        throw StateError('Cannot invert a singular spatial transform.');
      }
      final swap = augmented[column];
      augmented[column] = augmented[pivot];
      augmented[pivot] = swap;
      for (var index = 0; index < 8; index++) {
        augmented[column][index] /= divisor;
      }
      for (var row = 0; row < 4; row++) {
        if (row == column) continue;
        final factor = augmented[row][column];
        for (var index = 0; index < 8; index++) {
          augmented[row][index] -= factor * augmented[column][index];
        }
      }
    }
    return DigitMatrix4([
      for (var row = 0; row < 4; row++)
        for (var column = 0; column < 4; column++) augmented[row][column + 4],
    ]);
  }

  /// Decomposes an affine matrix only when it is representable as positive TRS.
  ///
  /// Column lengths are scale. Non-orthogonal normalized columns indicate
  /// shear; negative determinant indicates a reflection. Both are rejected
  /// instead of approximated.
  DigitSpatialTransform toSpatialTransform({double tolerance = 1e-9}) {
    if (!tolerance.isFinite || tolerance < 0) {
      throw ArgumentError.value(tolerance, 'tolerance');
    }
    final m = values;
    if (m[12].abs() > tolerance ||
        m[13].abs() > tolerance ||
        m[14].abs() > tolerance ||
        (m[15] - 1).abs() > tolerance) {
      throw StateError('Only affine matrices can be decomposed to TRS.');
    }
    final c0 = DigitVector3(m[0], m[4], m[8]);
    final c1 = DigitVector3(m[1], m[5], m[9]);
    final c2 = DigitVector3(m[2], m[6], m[10]);
    double length(DigitVector3 v) =>
        math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
    double dot(DigitVector3 a, DigitVector3 b) =>
        a.x * b.x + a.y * b.y + a.z * b.z;
    final sx = length(c0);
    final sy = length(c1);
    final sz = length(c2);
    if ([sx, sy, sz].any((value) => !value.isFinite || value <= tolerance)) {
      throw StateError('Singular transforms cannot be represented as TRS.');
    }
    final n0 = DigitVector3(c0.x / sx, c0.y / sx, c0.z / sx);
    final n1 = DigitVector3(c1.x / sy, c1.y / sy, c1.z / sy);
    final n2 = DigitVector3(c2.x / sz, c2.y / sz, c2.z / sz);
    if (dot(n0, n1).abs() > tolerance ||
        dot(n0, n2).abs() > tolerance ||
        dot(n1, n2).abs() > tolerance) {
      throw StateError(
        'World transform contains shear and cannot be stored as TRS.',
      );
    }
    final determinant =
        n0.x * (n1.y * n2.z - n1.z * n2.y) -
        n1.x * (n0.y * n2.z - n0.z * n2.y) +
        n2.x * (n0.y * n1.z - n0.z * n1.y);
    if ((determinant - 1).abs() > tolerance) {
      throw StateError(
        'Reflected transforms cannot be represented by positive TRS.',
      );
    }

    final r00 = n0.x, r01 = n1.x, r02 = n2.x;
    final r10 = n0.y, r11 = n1.y, r12 = n2.y;
    final r20 = n0.z, r21 = n1.z, r22 = n2.z;
    final trace = r00 + r11 + r22;
    late double qx, qy, qz, qw;
    if (trace > 0) {
      final scale = math.sqrt(trace + 1) * 2;
      qw = 0.25 * scale;
      qx = (r21 - r12) / scale;
      qy = (r02 - r20) / scale;
      qz = (r10 - r01) / scale;
    } else if (r00 > r11 && r00 > r22) {
      final scale = math.sqrt(1 + r00 - r11 - r22) * 2;
      qw = (r21 - r12) / scale;
      qx = 0.25 * scale;
      qy = (r01 + r10) / scale;
      qz = (r02 + r20) / scale;
    } else if (r11 > r22) {
      final scale = math.sqrt(1 + r11 - r00 - r22) * 2;
      qw = (r02 - r20) / scale;
      qx = (r01 + r10) / scale;
      qy = 0.25 * scale;
      qz = (r12 + r21) / scale;
    } else {
      final scale = math.sqrt(1 + r22 - r00 - r11) * 2;
      qw = (r10 - r01) / scale;
      qx = (r02 + r20) / scale;
      qy = (r12 + r21) / scale;
      qz = 0.25 * scale;
    }
    return DigitSpatialTransform(
      translation: DigitVector3(m[3], m[7], m[11]),
      rotation: DigitQuaternion(qx, qy, qz, qw).normalized(),
      scale: DigitVector3(sx, sy, sz),
    ).validated();
  }

  DigitVector3 transformPoint(DigitVector3 point) {
    point.validated();
    final m = values;
    final x = m[0] * point.x + m[1] * point.y + m[2] * point.z + m[3];
    final y = m[4] * point.x + m[5] * point.y + m[6] * point.z + m[7];
    final z = m[8] * point.x + m[9] * point.y + m[10] * point.z + m[11];
    final w = m[12] * point.x + m[13] * point.y + m[14] * point.z + m[15];
    if (!w.isFinite || w.abs() <= 1e-12) {
      throw StateError(
        'Point transformed to an invalid homogeneous coordinate.',
      );
    }
    return DigitVector3(x / w, y / w, z / w).validated();
  }

  @override
  bool operator ==(Object other) =>
      other is DigitMatrix4 && _listEquals(values, other.values);

  @override
  int get hashCode => Object.hashAll(values);
}

/// Explicit one-way migration from the planar v1 in-memory document.
///
/// Existing rectangle coordinates and dimensions are preserved as the v2
/// footprint. The old normalized pivot is accounted for in the new origin
/// translation, so the transformed plan corners remain in the same positions.
/// No height or physical unit is invented.
DigitSpatialDocument migrateDigitDocumentV1ToSpatialV2(
  DigitDocument source, {
  required DigitSpatialCoordinateFrame coordinateFrame,
}) {
  final nodes = source.nodes
      .map((node) {
        final angle = node.transform.rotationDegrees * math.pi / 180;
        final cosine = math.cos(angle);
        final sine = math.sin(angle);
        final pivotX =
            node.geometry.left + node.geometry.width * node.transform.pivotX;
        final pivotY =
            node.geometry.top + node.geometry.height * node.transform.pivotY;
        final dx = node.geometry.left - pivotX;
        final dy = node.geometry.top - pivotY;
        final originX = pivotX + dx * cosine - dy * sine;
        final originY = pivotY + dx * sine + dy * cosine;
        final halfAngle = angle / 2;
        return DigitSpatialNode(
          id: node.id,
          kind: node.kind,
          kindVersion: node.kindVersion,
          domainEntityId: node.domainEntityId,
          name: node.name,
          groupId: node.groupId,
          isVisible: node.isVisible,
          isLocked: node.isLocked,
          geometry: DigitSpatialGeometry(
            footprintWidth: node.geometry.width,
            footprintDepth: node.geometry.height,
            transform: DigitSpatialTransform(
              translation: DigitVector3(originX, originY, 0),
              rotation: DigitQuaternion(
                0,
                0,
                math.sin(halfAngle),
                math.cos(halfAngle),
              ).normalized(),
            ),
          ),
          properties: node.properties,
        );
      })
      .toList(growable: false);
  return DigitSpatialDocument(
    id: source.id,
    coordinateFrame: coordinateFrame,
    nodes: nodes,
  );
}

Map<String, Object?> _copyJsonMap(Map<String, Object?> source) =>
    (jsonDecode(jsonEncode(source)) as Map).cast<String, Object?>();

void _requireNonBlank(String value, String name) {
  if (value.trim().isEmpty) throw ArgumentError.value(value, name);
}

bool _listEquals(List<double> a, List<double> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

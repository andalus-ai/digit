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
    if (domainEntityId != null) _requireNonBlank(domainEntityId!, 'domainEntityId');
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
        id, kind, kindVersion, domainEntityId, name, groupId, isVisible,
        isLocked, parentId, geometry, jsonEncode(_properties),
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
        throw ArgumentError('Unknown parent "$parentId" for node "${node.id}".');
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

/// A finite 4×4 affine matrix using row-major storage and column vectors.
final class DigitMatrix4 {
  DigitMatrix4(List<double> values)
      : values = List.unmodifiable(values) {
    if (values.length != 16 || values.any((value) => !value.isFinite)) {
      throw ArgumentError.value(values, 'values', 'Expected 16 finite values.');
    }
  }

  static final identity = DigitMatrix4([
    1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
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
      0, 0, 0, 1,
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

  DigitVector3 transformPoint(DigitVector3 point) {
    point.validated();
    final m = values;
    final x = m[0] * point.x + m[1] * point.y + m[2] * point.z + m[3];
    final y = m[4] * point.x + m[5] * point.y + m[6] * point.z + m[7];
    final z = m[8] * point.x + m[9] * point.y + m[10] * point.z + m[11];
    final w = m[12] * point.x + m[13] * point.y + m[14] * point.z + m[15];
    if (!w.isFinite || w.abs() <= 1e-12) {
      throw StateError('Point transformed to an invalid homogeneous coordinate.');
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
  final nodes = source.nodes.map((node) {
    final angle = node.transform.rotationDegrees * math.pi / 180;
    final cosine = math.cos(angle);
    final sine = math.sin(angle);
    final pivotX = node.geometry.left +
        node.geometry.width * node.transform.pivotX;
    final pivotY = node.geometry.top +
        node.geometry.height * node.transform.pivotY;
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
          rotation: DigitQuaternion(0, 0, math.sin(halfAngle), math.cos(halfAngle))
              .normalized(),
        ),
      ),
      properties: node.properties,
    );
  }).toList(growable: false);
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

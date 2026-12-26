import 'dart:convert';

import '../digit_spatial_document.dart';
import '../digit_spatial_geometry.dart';

/// Envelope identifier for the versioned spatial document.
const spatialDocumentSchema = 'alhambra.layout.spatial-document';

/// First released spatial-document schema version.
const spatialDocumentSchemaVersion = 2;

/// Strict JSON codec for the schema-v2 spatial document.
///
/// This codec is separate from [CanonicalLayoutCodec]; schema v1 remains
/// unchanged and continues to be read/written by its existing codec.
abstract final class DigitSpatialDocumentCodec {
  static Map<String, Object?> encode(DigitSpatialDocument document) => {
        'schema': spatialDocumentSchema,
        'schemaVersion': spatialDocumentSchemaVersion,
        'document': {
          'id': document.id,
          'coordinateFrame': {
            'id': document.coordinateFrame.id,
            'unit': document.coordinateFrame.unit,
            'axisConvention': document.coordinateFrame.axisConvention,
          },
          'nodes': document.nodes.map(_encodeNode).toList(growable: false),
        },
      };

  static String encodeString(
    DigitSpatialDocument document, {
    bool pretty = false,
  }) {
    final value = encode(document);
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(value)
        : jsonEncode(value);
  }

  static DigitSpatialDocument decodeString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('A spatial document must be a JSON object.');
    }
    return decode(_stringMap(decoded, 'root'));
  }

  static DigitSpatialDocument decode(Map<String, Object?> source) {
    if (source['schema'] != spatialDocumentSchema) {
      throw FormatException('Expected schema $spatialDocumentSchema.');
    }
    final version = source['schemaVersion'];
    if (version is! int) {
      throw const FormatException('schemaVersion must be an integer.');
    }
    if (version != spatialDocumentSchemaVersion) {
      throw UnsupportedError('Unsupported spatial schema version: $version');
    }
    final rawDocument = source['document'];
    if (rawDocument is! Map) {
      throw const FormatException('document must be an object.');
    }
    final data = _stringMap(rawDocument, 'document');
    final id = data['id'];
    final rawFrame = data['coordinateFrame'];
    final rawNodes = data['nodes'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('document.id must be a nonblank string.');
    }
    if (rawFrame is! Map) {
      throw const FormatException('document.coordinateFrame must be an object.');
    }
    if (rawNodes is! List) {
      throw const FormatException('document.nodes must be an array.');
    }
    final frameData = _stringMap(rawFrame, 'coordinateFrame');
    final frameId = frameData['id'];
    final unit = frameData['unit'];
    final axes = frameData['axisConvention'];
    if (frameId is! String || unit is! String || axes is! String) {
      throw const FormatException(
        'coordinateFrame requires string id, unit and axisConvention.',
      );
    }
    late final DigitSpatialCoordinateFrame frame;
    try {
      frame = DigitSpatialCoordinateFrame(
        id: frameId,
        unit: unit,
        axisConvention: axes,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid coordinate frame: $error');
    }
    final nodes = rawNodes.map((raw) {
      if (raw is! Map) throw const FormatException('Each node must be an object.');
      try {
        return _decodeNode(_stringMap(raw, 'node'));
      } on ArgumentError catch (error) {
        throw FormatException('Invalid spatial node: $error');
      } on FormatException {
        rethrow;
      }
    }).toList(growable: false);
    try {
      return DigitSpatialDocument(
        id: id,
        coordinateFrame: frame,
        nodes: nodes,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid spatial document: $error');
    }
  }

  static Map<String, Object?> _encodeNode(DigitSpatialNode node) {
    final geometry = node.geometry;
    final transform = geometry.transform;
    return {
      'id': node.id,
      'kind': node.kind,
      if (node.kindVersion != null) 'kindVersion': node.kindVersion,
      if (node.domainEntityId != null) 'domainEntityId': node.domainEntityId,
      if (node.name != null) 'name': node.name,
      if (node.groupId != null) 'groupId': node.groupId,
      'visible': node.isVisible,
      'locked': node.isLocked,
      if (node.parentId != null) 'parentId': node.parentId,
      'geometry': {
        'footprintWidth': geometry.footprintWidth,
        'footprintDepth': geometry.footprintDepth,
        'capability': geometry.capability.name,
        if (geometry.height != null) 'height': geometry.height,
        'transform': {
          'translation': _encodeVector(transform.translation),
          'rotation': _encodeQuaternion(transform.rotation),
          'scale': _encodeVector(transform.scale),
        },
      },
      'properties': node.properties,
    };
  }

  static DigitSpatialNode _decodeNode(Map<String, Object?> data) {
    final id = data['id'];
    final kind = data['kind'];
    final geometryValue = data['geometry'];
    final propertiesValue = data['properties'] ?? const <String, Object?>{};
    final kindVersion = data['kindVersion'];
    final domainEntityId = data['domainEntityId'];
    final name = data['name'];
    final groupId = data['groupId'];
    final visible = data['visible'] ?? true;
    final locked = data['locked'] ?? false;
    final parentId = data['parentId'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('node.id must be a nonblank string.');
    }
    if (kind is! String || kind.trim().isEmpty) {
      throw const FormatException('node.kind must be a nonblank string.');
    }
    if (geometryValue is! Map) {
      throw const FormatException('node.geometry must be an object.');
    }
    if (propertiesValue is! Map) {
      throw const FormatException('node.properties must be an object.');
    }
    if (kindVersion != null && kindVersion is! int) {
      throw const FormatException('node.kindVersion must be an integer.');
    }
    if (domainEntityId != null && domainEntityId is! String) {
      throw const FormatException('node.domainEntityId must be a string.');
    }
    if (name != null && name is! String) {
      throw const FormatException('node.name must be a string.');
    }
    if (groupId != null && groupId is! String) {
      throw const FormatException('node.groupId must be a string.');
    }
    if (parentId != null && parentId is! String) {
      throw const FormatException('node.parentId must be a string.');
    }
    if (visible is! bool || locked is! bool) {
      throw const FormatException('node.visible and node.locked must be booleans.');
    }
    final geometry = _stringMap(geometryValue, 'node.geometry');
    final rawHeight = geometry['height'];
    final rawCapability = geometry['capability'] ?? 'footprint';
    if (rawCapability is! String ||
        !DigitSpatialGeometryCapability.values.any((value) => value.name == rawCapability)) {
      throw const FormatException('geometry.capability is unknown.');
    }
    if (rawHeight != null && rawHeight is! num) {
      throw const FormatException('geometry.height must be a number or null.');
    }
    final rawTransform = geometry['transform'];
    if (rawTransform is! Map) {
      throw const FormatException('geometry.transform must be an object.');
    }
    final transform = _stringMap(rawTransform, 'geometry.transform');
    final translation = _decodeVector(transform['translation'], 'translation');
    final rotation = _decodeQuaternion(transform['rotation']);
    final scale = _decodeVector(transform['scale'], 'scale');
    return DigitSpatialNode(
      id: id,
      kind: kind,
      kindVersion: kindVersion as int?,
      domainEntityId: domainEntityId as String?,
      name: name as String?,
      groupId: groupId as String?,
      isVisible: visible,
      isLocked: locked,
      parentId: parentId as String?,
      geometry: DigitSpatialGeometry(
        footprintWidth: _number(geometry, 'footprintWidth'),
        footprintDepth: _number(geometry, 'footprintDepth'),
        height: rawHeight == null ? null : (rawHeight as num).toDouble(),
        capability: DigitSpatialGeometryCapability.values.byName(rawCapability),
        transform: DigitSpatialTransform(
          translation: translation,
          rotation: rotation,
          scale: scale,
        ),
      ),
      properties: _stringMap(propertiesValue, 'node.properties'),
    );
  }
}

Map<String, Object?> _encodeVector(DigitVector3 value) => {
      'x': value.x,
      'y': value.y,
      'z': value.z,
    };

Map<String, Object?> _encodeQuaternion(DigitQuaternion value) => {
      'x': value.x,
      'y': value.y,
      'z': value.z,
      'w': value.w,
    };

DigitVector3 _decodeVector(Object? value, String label) {
  if (value is! Map) throw FormatException('$label must be an object.');
  final data = _stringMap(value, label);
  return DigitVector3(
    _number(data, 'x'),
    _number(data, 'y'),
    _number(data, 'z'),
  ).validated(name: label);
}

DigitQuaternion _decodeQuaternion(Object? value) {
  if (value is! Map) {
    throw const FormatException('rotation must be a quaternion object.');
  }
  final data = _stringMap(value, 'rotation');
  return DigitQuaternion(
    _number(data, 'x'),
    _number(data, 'y'),
    _number(data, 'z'),
    _number(data, 'w'),
  ).validated();
}

double _number(Map<String, Object?> values, String key) {
  final value = values[key];
  if (value is! num || !value.isFinite) {
    throw FormatException('$key must be a finite number.');
  }
  return value.toDouble();
}

Map<String, Object?> _stringMap(Map source, String label) {
  final result = <String, Object?>{};
  for (final entry in source.entries) {
    if (entry.key is! String) {
      throw FormatException('$label keys must be strings.');
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

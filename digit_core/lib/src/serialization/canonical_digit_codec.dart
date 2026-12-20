import 'dart:convert';

import '../geometry/digit_rect.dart';
import '../digit_document.dart';
import '../digit_transform.dart';

/// Canonical Alhambra layout document envelope identifier.
const canonicalLayoutSchema = 'alhambra.layout.document';

/// Current canonical layout document schema version.
const canonicalLayoutSchemaVersion = 1;

/// Versioned serializer for the shared, domain-neutral layout document.
///
/// Unlike [LegacyLayoutCodec], this codec maps the in-memory editing contract
/// to an explicit schema. It does not serialize editor history, viewport state,
/// selection, transient gestures, or server concurrency tokens.
abstract final class CanonicalLayoutCodec {
  static Map<String, Object?> encode(LayoutDocument document) => {
        'schema': canonicalLayoutSchema,
        'schemaVersion': canonicalLayoutSchemaVersion,
        'document': {
          'id': document.id,
          'nodes': document.nodes.map(_encodeNode).toList(growable: false),
        },
      };

  static String encodeString(LayoutDocument document, {bool pretty = false}) {
    final value = encode(document);
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(value)
        : jsonEncode(value);
  }

  static LayoutDocument decodeString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('A canonical layout must be a JSON object.');
    }
    return decode(_stringMap(decoded, 'root'));
  }

  static LayoutDocument decode(Map<String, Object?> source) {
    if (source['schema'] != canonicalLayoutSchema) {
      throw FormatException('Expected schema $canonicalLayoutSchema.');
    }
    final version = source['schemaVersion'];
    if (version is! int) {
      throw const FormatException('schemaVersion must be an integer.');
    }
    if (version != canonicalLayoutSchemaVersion) {
      throw UnsupportedError(
        'Unsupported $canonicalLayoutSchema schema version: $version',
      );
    }
    final rawDocument = source['document'];
    if (rawDocument is! Map) {
      throw const FormatException('document must be an object.');
    }
    final data = _stringMap(rawDocument, 'document');
    final id = data['id'];
    final rawNodes = data['nodes'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('document.id must be a nonblank string.');
    }
    if (rawNodes is! List) {
      throw const FormatException('document.nodes must be an array.');
    }
    final nodes = rawNodes.map((raw) {
      if (raw is! Map) throw const FormatException('Each node must be an object.');
      try {
        return _decodeNode(_stringMap(raw, 'node'));
      } on ArgumentError catch (error) {
        throw FormatException('Invalid node: $error');
      } on FormatException {
        rethrow;
      }
    }).toList(growable: false);
    try {
      // Revisions are local editing counters, never durable server versions.
      return LayoutDocument(id: id, nodes: nodes);
    } on ArgumentError catch (error) {
      throw FormatException('Invalid layout document: $error');
    }
  }

  static Map<String, Object?> _encodeNode(LayoutNode node) => {
        'id': node.id,
        'kind': node.kind,
        if (node.kindVersion != null) 'kindVersion': node.kindVersion,
        if (node.domainEntityId != null) 'domainEntityId': node.domainEntityId,
        if (node.name != null) 'name': node.name,
        if (node.groupId != null) 'groupId': node.groupId,
        'visible': node.isVisible,
        'locked': node.isLocked,
        'geometry': {
          'left': node.geometry.left,
          'top': node.geometry.top,
          'width': node.geometry.width,
          'height': node.geometry.height,
        },
        if (node.transform != const LayoutTransform()) 'transform': {
          'rotationDegrees': node.transform.rotationDegrees,
          'pivotX': node.transform.pivotX,
          'pivotY': node.transform.pivotY,
        },
        'properties': node.properties,
      };

  static LayoutNode _decodeNode(Map<String, Object?> data) {
    final id = data['id'];
    final kind = data['kind'];
    final geometry = data['geometry'];
    final properties = data['properties'] ?? const <String, Object?>{};
    final rawTransform = data['transform'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('node.id must be a nonblank string.');
    }
    if (kind is! String || kind.trim().isEmpty) {
      throw const FormatException('node.kind must be a nonblank string.');
    }
    if (geometry is! Map) {
      throw const FormatException('node.geometry must be an object.');
    }
    if (rawTransform != null && rawTransform is! Map) {
      throw const FormatException('node.transform must be an object.');
    }
    if (properties is! Map) {
      throw const FormatException('node.properties must be an object.');
    }
    final rect = _stringMap(geometry, 'node.geometry');
    final kindVersion = data['kindVersion'];
    final domainEntityId = data['domainEntityId'];
    final name = data['name'];
    final groupId = data['groupId'];
    final visible = data['visible'] ?? true;
    final locked = data['locked'] ?? false;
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
    if (visible is! bool || locked is! bool) {
      throw const FormatException('node.visible and node.locked must be booleans.');
    }
    final transformData = rawTransform == null
        ? <String, Object?>{}
        : _stringMap(rawTransform as Map, 'node.transform');
    final transform = LayoutTransform(
      rotationDegrees: _optionalNumber(transformData, 'rotationDegrees', 0),
      pivotX: _optionalNumber(transformData, 'pivotX', 0.5),
      pivotY: _optionalNumber(transformData, 'pivotY', 0.5),
    );
    return LayoutNode(
      id: id,
      kind: kind,
      kindVersion: kindVersion as int?,
      domainEntityId: domainEntityId as String?,
      name: name as String?,
      groupId: groupId as String?,
      isVisible: visible,
      isLocked: locked,
      transform: transform,
      geometry: LayoutRect(
        left: _number(rect, 'left'),
        top: _number(rect, 'top'),
        width: _number(rect, 'width'),
        height: _number(rect, 'height'),
      ).validated(),
      properties: _stringMap(properties, 'node.properties'),
    );
  }
}

double _optionalNumber(Map<String, Object?> values, String key, double fallback) {
  final value = values[key];
  if (value == null) return fallback;
  if (value is! num || !value.isFinite) {
    throw FormatException('transform.$key must be a finite number.');
  }
  return value.toDouble();
}

double _number(Map<String, Object?> values, String key) {
  final value = values[key];
  if (value is! num || !value.isFinite) {
    throw FormatException('geometry.$key must be a finite number.');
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

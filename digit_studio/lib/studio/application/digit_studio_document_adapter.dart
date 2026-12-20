import 'dart:convert';

import 'package:alhambra_digit_core/digit_core.dart';

import '../domain/digit_schema.dart';
import '../domain/geometry.dart';

/// A Core document paired with the Studio-owned fields that Core deliberately
/// does not model (domain preset, canvas/grid metadata, hierarchy and status).
///
/// The sidecar is scoped to this adapter value and follows stable node IDs.
/// It is not part of the canonical Core document or a source of authorization.
final class DigitStudioDocument {
  DigitStudioDocument._(this.document, this._studioPayload);

  final LayoutDocument document;
  final Map<String, Object?> _studioPayload;

  /// Rebuilds the legacy Studio JSON shape from the current Core snapshot.
  ///
  /// Unknown root and element fields are retained. Existing element metadata
  /// (including parentId and status) follows its stable editor node ID.
  Map<String, Object?> toStudioJson() {
    final root = _copyMap(_studioPayload);
    final originalElements = root['elements'];
    final byId = <String, Map<String, Object?>>{};
    if (originalElements is List) {
      for (final raw in originalElements) {
        if (raw is Map && raw['id'] is String) {
          byId[raw['id'] as String] = _copyMap(_stringMap(raw));
        }
      }
    }

    root['id'] = document.id;
    root['elements'] = document.nodes.map((node) {
      final element = byId[node.id] ?? <String, Object?>{};
      element
        ..['id'] = node.id
        ..['typeId'] = node.kind
        ..['label'] = node.name ?? ''
        ..['position'] = {'x': node.geometry.left, 'y': node.geometry.top}
        ..['size'] = {
          'width': node.geometry.width,
          'depth': node.geometry.height,
        };
      if (element.containsKey('rotationDeg') || node.transform.rotationDegrees != 0) {
        element['rotationDeg'] = node.transform.rotationDegrees;
      }
      if (element.containsKey('pivotX') || node.transform.pivotX != 0.5) {
        element['pivotX'] = node.transform.pivotX;
      }
      if (element.containsKey('pivotY') || node.transform.pivotY != 0.5) {
        element['pivotY'] = node.transform.pivotY;
      }
      if (element.containsKey('locked') || node.isLocked) {
        element['locked'] = node.isLocked;
      }
      if (element.containsKey('properties') || node.properties.isNotEmpty) {
        element['properties'] = node.properties;
      }
      if (!node.isVisible || element.containsKey('visible')) {
        element['visible'] = node.isVisible;
      }
      _writeOptional(element, 'domainEntityId', node.domainEntityId);
      _writeOptional(element, 'groupId', node.groupId);
      _writeOptional(element, 'kindVersion', node.kindVersion);
      return element;
    }).toList(growable: false);
    return root;
  }

  /// Replaces the Core snapshot while retaining Studio-owned sidecar metadata.
  DigitStudioDocument withDocument(LayoutDocument next) {
    if (next.id != document.id) {
      throw ArgumentError('A Studio adapter snapshot cannot change document identity.');
    }
    return DigitStudioDocument._(next, _copyMap(_studioPayload));
  }

  /// Returns a paired snapshot with one Studio hierarchy relationship changed.
  DigitStudioDocument withParent(String nodeId, String? parentId) =>
      withParents({nodeId: parentId});

  /// Applies several Studio hierarchy changes atomically to the sidecar.
  DigitStudioDocument withParents(Map<String, String?> parentIds) {
    if (parentIds.isEmpty) return this;
    final knownIds = document.nodes.map((node) => node.id).toSet();
    if (!knownIds.containsAll(parentIds.keys)) {
      throw ArgumentError('All hierarchy node IDs must belong to this document.');
    }
    for (final entry in parentIds.entries) {
      final parentId = entry.value;
      if (parentId != null && !knownIds.contains(parentId)) {
        throw StateError('Unknown parent layout node: $parentId');
      }
      if (entry.key == parentId) {
        throw ArgumentError('A node cannot be its own parent.');
      }
    }
    final payload = _copyMap(_studioPayload);
    final rawElements = payload['elements'];
    if (rawElements is! List) throw StateError('Studio document elements must be a list.');
    final elements = rawElements.whereType<Map>().map(_stringMap).toList();
    final byId = <String, Map<String, Object?>>{
      for (final element in elements)
        if (element['id'] is String) element['id'] as String: element,
    };
    for (final nodeId in parentIds.keys) {
      if (byId.containsKey(nodeId)) continue;
      final node = document.nodeById(nodeId);
      if (node == null) {
        throw StateError('Studio sidecar is missing node: $nodeId');
      }
      final created = <String, Object?>{'id': nodeId};
      byId[nodeId] = created;
      elements.add(created);
    }
    String? parentOf(String id) => parentIds.containsKey(id)
        ? parentIds[id]
        : byId[id]?['parentId'] as String?;
    for (final nodeId in knownIds) {
      final visited = <String>{nodeId};
      var ancestor = parentOf(nodeId);
      while (ancestor != null && knownIds.contains(ancestor)) {
        if (!visited.add(ancestor)) {
          throw ArgumentError('Studio hierarchy cannot contain a parent cycle.');
        }
        ancestor = parentOf(ancestor);
      }
    }
    var changed = false;
    for (final entry in parentIds.entries) {
      final target = byId[entry.key]!;
      if (target['parentId'] == entry.value) continue;
      changed = true;
      if (entry.value == null) {
        target.remove('parentId');
      } else {
        target['parentId'] = entry.value;
      }
    }
    if (!changed) return this;
    payload['elements'] = elements;
    return DigitStudioDocument._(document, payload);
  }
}

/// Lossless bridge between Studio's persisted JSON contract and Digit Core.
///
/// Studio coordinates are metres. Core coordinates are logical units, so this
/// adapter deliberately maps them 1:1 and retains the Studio unit convention
/// in the original Studio payload. It does not convert or infer physical units.
///
/// Parent relationships, operational status, canvas/grid settings, domain
/// identity and unknown JSON fields remain Studio-owned sidecar data. They are
/// intentionally not smuggled into Core's generic geometry or properties.
abstract final class DigitStudioDocumentAdapter {
  /// Updates generated canvas metadata without moving it into the Core model.
  DigitStudioDocument withGeneratedCanvas({
    required Size2D canvasSize,
    required double gridSize,
    required Map<String, String?> parentIds,
  }) {
    // Validate hierarchy against the generated document first, then create a
    // clean sidecar. Deterministic generator IDs may overlap old IDs; retaining
    // those old element maps would accidentally copy runtime status/bindings.
    final validated = withParents(parentIds);
    final payload = _copyMap(validated._studioPayload);
    payload['canvasSize'] = {
      'width': canvasSize.width,
      'depth': canvasSize.depth,
    };
    payload['gridSize'] = gridSize;
    payload['elements'] = document.nodes.map((node) {
      final parentId = parentIds[node.id];
      return <String, Object?>{
        'id': node.id,
        if (parentId != null) 'parentId': parentId,
      };
    }).toList(growable: false);
    return DigitStudioDocument._(document, payload);
  }

  /// Decodes the current Studio JSON shape into a Core document plus sidecar.
  static DigitStudioDocument decode(Map<String, Object?> studioJson) {
    final payload = _copyMap(studioJson);
    final schema = LayoutSchema.fromJson(payload.cast<String, dynamic>());
    final nodes = schema.elements.map((element) {
      final raw = _findRawElement(payload, element.id);
      final rotation = raw['rotationDeg'];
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
          rotationDegrees: rotation is num ? rotation.toDouble() : element.rotationDeg,
          pivotX: raw['pivotX'] is num ? (raw['pivotX'] as num).toDouble() : 0.5,
          pivotY: raw['pivotY'] is num ? (raw['pivotY'] as num).toDouble() : 0.5,
        ).validated(),
        isLocked: element.locked,
        domainEntityId: raw['domainEntityId'] as String?,
        groupId: raw['groupId'] as String?,
        kindVersion: raw['kindVersion'] as int?,
        isVisible: raw['visible'] is bool ? raw['visible'] as bool : true,
        properties: _jsonObjectMap(element.properties),
      );
    }).toList(growable: false);

    // Validate the complete graph at the Core boundary (including duplicate IDs).
    final document = LayoutDocument(id: schema.id, nodes: nodes);
    return DigitStudioDocument._(document, payload);
  }

  /// Encodes the current Core snapshot back to Studio's established JSON shape.
  static Map<String, Object?> encode(DigitStudioDocument snapshot) =>
      snapshot.toStudioJson();

}

Map<String, Object?> _findRawElement(
  Map<String, Object?> payload,
  String id,
) {
  final elements = payload['elements'];
  if (elements is List) {
    for (final raw in elements) {
      if (raw is Map && raw['id'] == id) return _stringMap(raw);
    }
  }
  return const {};
}

Map<String, Object?> _jsonObjectMap(Map<String, dynamic> value) =>
    _copyMap(value.cast<String, Object?>());

Map<String, Object?> _copyMap(Map source) =>
    _stringMap(jsonDecode(jsonEncode(source)) as Map);

Map<String, Object?> _stringMap(Map source) {
  final result = <String, Object?>{};
  for (final entry in source.entries) {
    if (entry.key is! String) {
      throw const FormatException('Studio JSON object keys must be strings.');
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

void _writeOptional(Map<String, Object?> target, String key, Object? value) {
  if (value == null) {
    target.remove(key);
  } else {
    target[key] = value;
  }
}

import 'dart:convert';

import 'package:alhambra_layout_core/layout_core.dart';

sealed class LayoutShapeAssetDefinition {
  const LayoutShapeAssetDefinition();
  LayoutAssetReference get reference;
  String get displayName;
}

final class LayoutPathShapeAsset extends LayoutShapeAssetDefinition {
  const LayoutPathShapeAsset(this.definition);
  final LayoutShapeDefinition definition;
  @override
  LayoutAssetReference get reference => definition.reference;
  @override
  String get displayName => definition.displayName;
}

final class LayoutCompositeShapeAsset extends LayoutShapeAssetDefinition {
  const LayoutCompositeShapeAsset(this.definition);
  final LayoutCompositeShapeDefinition definition;
  @override
  LayoutAssetReference get reference => definition.reference;
  @override
  String get displayName => definition.displayName;
}

/// Versioned, strict JSON codec for existing core shape definitions.
abstract final class LayoutShapeAssetCodec {
  static const schema = 'alhambra.layout.shape';
  static const schemaVersion = 2;

  static String encode(LayoutShapeAssetDefinition asset) {
    final body = switch (asset) {
      LayoutPathShapeAsset(:final definition) => _encodePath(definition),
      LayoutCompositeShapeAsset(:final definition) => _encodeComposite(definition),
    };
    return jsonEncode({
      'schema': schema,
      'schemaVersion': schemaVersion,
      ...body,
    });
  }

  static LayoutShapeAssetDefinition decode(String source) {
    final decoded = jsonDecode(source);
    final root = _map(decoded, 'root');
    final version = root['schemaVersion'];
    if (root['schema'] != schema || version is! int || (version != 1 && version != 2)) {
      throw const FormatException('Unsupported layout shape schema or version.');
    }
    return switch (root['kind']) {
      'path' => LayoutPathShapeAsset(_decodePath(root)),
      'composite' => LayoutCompositeShapeAsset(_decodeComposite(root, schemaVersion: version)),
      _ => throw const FormatException('Unknown layout shape definition kind.'),
    };
  }

  static Map<String, Object?> _encodePath(LayoutShapeDefinition value) {
    value.validated();
    return {
      'kind': 'path',
      'reference': value.reference.toJson(),
      'displayName': value.displayName,
      if (value.description != null) 'description': value.description,
      'commands': [
        for (final command in value.commands) {
          'operation': command.operation.name,
          if (command.x1 != null) 'x1': command.x1,
          if (command.y1 != null) 'y1': command.y1,
          if (command.x2 != null) 'x2': command.x2,
          if (command.y2 != null) 'y2': command.y2,
          if (command.x3 != null) 'x3': command.x3,
          if (command.y3 != null) 'y3': command.y3,
        },
      ],
    };
  }

  static Map<String, Object?> _encodeComposite(LayoutCompositeShapeDefinition value) {
    value.validated();
    if (value.parts.any((part) => part.partId == null)) {
      throw ArgumentError(
        'Composite parts must have stable IDs before encoding. '
        'Normalize legacy definitions explicitly with withStablePartIds.',
      );
    }
    return {
      'kind': 'composite',
      'reference': value.reference.toJson(),
      'displayName': value.displayName,
      if (value.description != null) 'description': value.description,
      'parts': [
        for (final part in value.parts) {
          'partId': part.partId!,
          'shape': part.shape.toJson(),
          'left': part.left,
          'top': part.top,
          'width': part.width,
          'height': part.height,
          'rotationDegrees': part.rotationDegrees,
        },
      ],
    };
  }

  static LayoutShapeDefinition _decodePath(Map<String, Object?> root) {
    final commands = root['commands'];
    if (commands is! List) throw const FormatException('Path commands must be an array.');
    return LayoutShapeDefinition(
      reference: LayoutMetadataAssetReference.fromJson(_map(root['reference'], 'reference')),
      displayName: _requiredString(root, 'displayName'),
      description: _optionalString(root, 'description'),
      commands: commands.map((raw) {
        final item = _map(raw, 'command');
        final operationName = _requiredString(item, 'operation');
        final operation = LayoutPathOperation.values.where((value) => value.name == operationName);
        if (operation.isEmpty) throw FormatException('Unknown path operation: $operationName.');
        return LayoutPathCommand(
          operation: operation.first,
          x1: _optionalNumber(item, 'x1'),
          y1: _optionalNumber(item, 'y1'),
          x2: _optionalNumber(item, 'x2'),
          y2: _optionalNumber(item, 'y2'),
          x3: _optionalNumber(item, 'x3'),
          y3: _optionalNumber(item, 'y3'),
        );
      }),
    ).validated();
  }

  static LayoutCompositeShapeDefinition _decodeComposite(
    Map<String, Object?> root, {
    required int schemaVersion,
  }) {
    final parts = root['parts'];
    if (parts is! List) throw const FormatException('Composite shape parts must be an array.');
    return LayoutCompositeShapeDefinition(
      reference: LayoutMetadataAssetReference.fromJson(_map(root['reference'], 'reference')),
      displayName: _requiredString(root, 'displayName'),
      description: _optionalString(root, 'description'),
      parts: parts.indexed.map((entry) {
        final index = entry.$1;
        final item = _map(entry.$2, 'part');
        final partId = schemaVersion == 1
            ? 'legacy:${_requiredString(_map(root['reference'], 'reference'), 'assetId')}@'
                '${_requiredNumber(_map(root['reference'], 'reference'), 'version').toInt()}:$index'
            : _requiredString(item, 'partId');
        return LayoutShapePart(
          partId: partId,
          shape: LayoutMetadataAssetReference.fromJson(_map(item['shape'], 'part shape')),
          left: _requiredNumber(item, 'left'),
          top: _requiredNumber(item, 'top'),
          width: _requiredNumber(item, 'width'),
          height: _requiredNumber(item, 'height'),
          rotationDegrees: _optionalNumber(item, 'rotationDegrees') ?? 0,
        );
      }),
    ).validated();
  }
}

Map<String, Object?> _map(Object? value, String label) {
  if (value is! Map) throw FormatException('$label must be an object.');
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) throw FormatException('$label keys must be strings.');
    result[entry.key as String] = entry.value;
  }
  return result;
}

String _requiredString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$key must be a nonblank string.');
  }
  return value;
}

String? _optionalString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('$key must be a string or null.');
}

double _requiredNumber(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! num || !value.isFinite) throw FormatException('$key must be finite.');
  return value.toDouble();
}

double? _optionalNumber(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is! num || !value.isFinite) throw FormatException('$key must be finite or null.');
  return value.toDouble();
}

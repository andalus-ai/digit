import 'dart:convert';

/// The legacy POS export wrapper identifier used by the existing editor.
const legacyLayoutExportSchema = 'kaysir.layout.export';

/// The legacy POS export wrapper version currently emitted by the editor.
const legacyLayoutExportSchemaVersion = 1;

/// A lossless, JSON-compatible snapshot of a legacy layout payload.
///
/// The document retains the original raw layout and export wrapper rather
/// than converting component kinds or domain properties into shared models.
/// Unknown fields and component type keys therefore survive decode/encode.
final class LegacyLayoutDocument {
  LegacyLayoutDocument._(this._root, this._layout, this.isExportPackage);

  final Map<String, Object?> _root;
  final Map<String, Object?> _layout;

  /// Whether the input used the known legacy export wrapper.
  final bool isExportPackage;

  /// The raw layout map, including fields not understood by this package.
  Map<String, Object?> get layoutData => _copyMap(_layout);

  /// Raw component maps, retained without interpreting their type keys.
  List<Map<String, Object?>> get components {
    final value = _layout['components'];
    if (value is! List) return const [];
    return List<Map<String, Object?>>.unmodifiable(
      value.whereType<Map>().map(
        (item) => _copyMap(_stringKeyedMap(item, 'component')),
      ),
    );
  }

  /// Component type keys exactly as persisted, including unknown keys.
  List<String?> get componentTypeKeys => List<String?>.unmodifiable(
        components.map((component) => component['type'] as String?),
      );

  /// The original export schema version, when this is an export package.
  int? get schemaVersion =>
      isExportPackage ? (_root['schemaVersion'] as num?)?.toInt() : null;

  /// Returns a defensive JSON-compatible copy of the original root payload.
  Map<String, Object?> toJson() => _copyMap(_root);

  String toJsonString({bool pretty = false}) => pretty
      ? const JsonEncoder.withIndent('  ').convert(_root)
      : jsonEncode(_root);
}

/// Reads and writes the existing raw layout and export-package formats.
///
/// This codec is a preservation boundary, not a domain mapper: it does not
/// coerce unknown component types, normalize defaults, or discard fields that
/// the shared core does not yet understand.
abstract final class LegacyLayoutCodec {
  static LegacyLayoutDocument decodeString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('A legacy layout must be a JSON object.');
    }
    return decode(_stringKeyedMap(decoded, 'root'));
  }

  static LegacyLayoutDocument decode(Map<String, Object?> source) {
    final root = _copyMap(source);
    final schema = root['schema'];
    final isKnownExport = schema == legacyLayoutExportSchema;

    if (!isKnownExport) {
      return LegacyLayoutDocument._(root, root, false);
    }

    final version = root['schemaVersion'];
    if (version is! num || version != legacyLayoutExportSchemaVersion) {
      throw UnsupportedError(
        'Unsupported $legacyLayoutExportSchema schema version: $version',
      );
    }

    final layout = root['layout'];
    if (layout is! Map) {
      throw const FormatException(
        'A legacy export package must contain a layout object.',
      );
    }

    return LegacyLayoutDocument._(
      root,
      _stringKeyedMap(layout, 'layout'),
      true,
    );
  }

  /// Encodes the unchanged payload shape originally supplied to decode.
  static String encode(
    LegacyLayoutDocument document, {
    bool pretty = false,
  }) =>
      document.toJsonString(pretty: pretty);
}

Map<String, Object?> _stringKeyedMap(Map source, String label) {
  final result = <String, Object?>{};
  for (final entry in source.entries) {
    if (entry.key is! String) {
      throw FormatException('$label object keys must be strings.');
    }
    result[entry.key as String] = _copyJsonValue(entry.value);
  }
  return result;
}

Map<String, Object?> _copyMap(Map<String, Object?> source) =>
    _stringKeyedMap(source, 'JSON');

Object? _copyJsonValue(Object? value) {
  if (value == null || value is String || value is bool) {
    return value;
  }
  if (value is num) {
    if (!value.isFinite) {
      throw const FormatException('JSON numbers must be finite.');
    }
    return value;
  }
  if (value is List) {
    return value.map(_copyJsonValue).toList(growable: false);
  }
  if (value is Map) {
    return _stringKeyedMap(value, 'nested JSON');
  }
  throw FormatException(
    'Value of type \${value.runtimeType} is not JSON-compatible.',
  );
}

import 'dart:convert';

import 'digit_asset_reference.dart';

/// Asset manifest envelope identifier for Alhambra layout documents.
const layoutAssetManifestSchema = 'alhambra.layout.assets';

/// Current asset manifest schema version.
const layoutAssetManifestSchemaVersion = 1;

/// Immutable ordered collection of stable asset references.
///
/// The manifest contains metadata only. The host resolves asset IDs to bytes
/// through its own storage adapter and applies authorization/tenant policy.
final class DigitAssetManifest {
  DigitAssetManifest({
    required this.layoutId,
    required Iterable<LayoutAssetReference> assets,
  }) : assets = List.unmodifiable(assets) {
    if (layoutId.trim().isEmpty) {
      throw ArgumentError.value(layoutId, 'layoutId');
    }
    final ids = this.assets.map((asset) => asset.id).toSet();
    if (ids.length != this.assets.length) {
      throw ArgumentError('Asset IDs must be unique within a manifest.');
    }
  }

  final String layoutId;
  final List<LayoutAssetReference> assets;

  LayoutAssetReference? assetById(String id) {
    for (final asset in assets) {
      if (asset.id == id) return asset;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'schema': layoutAssetManifestSchema,
        'schemaVersion': layoutAssetManifestSchemaVersion,
        'layoutId': layoutId,
        'assets': assets.map((asset) => asset.toJson()).toList(growable: false),
      };

  String encode({bool pretty = false}) {
    final value = toJson();
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(value)
        : jsonEncode(value);
  }

  factory DigitAssetManifest.fromJson(Map<String, Object?> json) {
    if (json['schema'] != layoutAssetManifestSchema) {
      throw FormatException('Expected schema $layoutAssetManifestSchema.');
    }
    final version = json['schemaVersion'];
    if (version is! int) {
      throw const FormatException('schemaVersion must be an integer.');
    }
    if (version != layoutAssetManifestSchemaVersion) {
      throw UnsupportedError('Unsupported asset manifest version: $version');
    }
    final layoutId = json['layoutId'];
    final rawAssets = json['assets'];
    if (layoutId is! String || layoutId.trim().isEmpty) {
      throw const FormatException('layoutId must be a nonblank string.');
    }
    if (rawAssets is! List) {
      throw const FormatException('assets must be an array.');
    }
    final assets = rawAssets.map((raw) {
      if (raw is! Map) throw const FormatException('Each asset must be an object.');
      final data = <String, Object?>{};
      for (final entry in raw.entries) {
        if (entry.key is! String) {
          throw const FormatException('Asset keys must be strings.');
        }
        data[entry.key as String] = entry.value;
      }
      return LayoutAssetReference.fromJson(data);
    }).toList(growable: false);
    try {
      return DigitAssetManifest(layoutId: layoutId, assets: assets);
    } on ArgumentError catch (error) {
      throw FormatException('Invalid asset manifest: $error');
    }
  }

  factory DigitAssetManifest.decode(String source) {
    final value = jsonDecode(source);
    if (value is! Map) {
      throw const FormatException('An asset manifest must be a JSON object.');
    }
    final data = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw const FormatException('Manifest keys must be strings.');
      }
      data[entry.key as String] = entry.value;
    }
    return DigitAssetManifest.fromJson(data);
  }
}


/// Backward-compatible Layout names for existing consumers.
typedef LayoutAssetManifest = DigitAssetManifest;

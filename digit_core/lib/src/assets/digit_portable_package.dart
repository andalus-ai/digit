import 'dart:convert';

import '../digit_document.dart';
import '../serialization/canonical_digit_codec.dart';
import 'digit_asset_manifest.dart';

/// Portable layout package envelope identifier.
const layoutPortablePackageSchema = 'alhambra.layout.package';

/// Current portable layout package schema version.
const layoutPortablePackageSchemaVersion = 1;

/// Computes a SHA-256 hex digest for the supplied bytes.
typedef LayoutSha256Digest = String Function(List<int> bytes);

/// Explicit link between a document node and one packaged asset.
///
/// Core does not inspect extension-owned node properties to discover asset
/// references. The importing host/extension supplies this usage index.
final class DigitAssetUsage {
  DigitAssetUsage({
    required this.assetId,
    required this.nodeId,
    this.role = 'primary',
  }) {
    if (assetId.trim().isEmpty || nodeId.trim().isEmpty || role.trim().isEmpty) {
      throw ArgumentError('Asset usage IDs and role must be nonblank.');
    }
  }

  final String assetId;
  final String nodeId;
  final String role;

  Map<String, Object?> toJson() => {
        'assetId': assetId,
        'nodeId': nodeId,
        'role': role,
      };

  factory DigitAssetUsage.fromJson(Map<String, Object?> json) {
    final assetId = json['assetId'];
    final nodeId = json['nodeId'];
    final role = json['role'] ?? 'primary';
    if (assetId is! String || nodeId is! String || role is! String) {
      throw const FormatException('Asset usage fields must be strings.');
    }
    try {
      return DigitAssetUsage(assetId: assetId, nodeId: nodeId, role: role);
    } on ArgumentError catch (error) {
      throw FormatException('Invalid asset usage: $error');
    }
  }
}

/// A validated in-memory representation of a portable layout export.
///
/// The JSON index carries the canonical document, asset manifest and explicit
/// usage index. Binary payloads are carried separately, keyed by stable asset
/// ID, so a ZIP, stream or platform-specific container can be added by hosts.
final class DigitPortablePackage {
  DigitPortablePackage({
    required this.document,
    required this.assetManifest,
    required Map<String, List<int>> assetBytes,
    required Iterable<DigitAssetUsage> assetUsages,
  })  : assetUsages = List.unmodifiable(assetUsages),
        _assetBytes = _copyBytes(assetBytes) {
    if (document.id != assetManifest.layoutId) {
      throw ArgumentError('Document ID must match the asset manifest layout ID.');
    }
    final manifestIds = assetManifest.assets.map((asset) => asset.id).toSet();
    final byteIds = _assetBytes.keys.toSet();
    if (manifestIds.length != byteIds.length ||
        !manifestIds.containsAll(byteIds) ||
        !byteIds.containsAll(manifestIds)) {
      throw ArgumentError('Binary asset IDs must exactly match manifest asset IDs.');
    }

    final usageKeys = <String>{};
    final usedAssets = <String>{};
    for (final usage in this.assetUsages) {
      if (document.nodeById(usage.nodeId) == null) {
        throw ArgumentError('Asset usage references unknown node: ${usage.nodeId}');
      }
      if (!manifestIds.contains(usage.assetId)) {
        throw ArgumentError('Asset usage references unknown asset: ${usage.assetId}');
      }
      final key = '${usage.nodeId}\u0000${usage.assetId}\u0000${usage.role}';
      if (!usageKeys.add(key)) {
        throw ArgumentError('Duplicate asset usage for node/asset/role.');
      }
      usedAssets.add(usage.assetId);
    }
    if (usedAssets.length != manifestIds.length) {
      throw ArgumentError('Every packaged asset must be referenced by at least one node.');
    }
  }

  final LayoutDocument document;
  final LayoutAssetManifest assetManifest;
  final List<DigitAssetUsage> assetUsages;
  final Map<String, List<int>> _assetBytes;

  /// Returns defensive copies of binary payloads.
  Map<String, List<int>> get assetBytes => _copyBytes(_assetBytes);

  /// JSON-only index. Binary bytes are deliberately stored separately.
  Map<String, Object?> toIndexJson() => {
        'schema': layoutPortablePackageSchema,
        'schemaVersion': layoutPortablePackageSchemaVersion,
        'document': CanonicalLayoutCodec.encode(document),
        'assetManifest': assetManifest.toJson(),
        'assetUsages': assetUsages.map((usage) => usage.toJson()).toList(growable: false),
      };

  String encodeIndex({bool pretty = false}) {
    final value = toIndexJson();
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(value)
        : jsonEncode(value);
  }

  /// Checks byte lengths and, when declared, verifies SHA-256 digests.
  ///
  /// The host supplies the digest implementation so pure-Dart core does not
  /// choose a crypto package or make assumptions about platform APIs.
  void validateIntegrity({required LayoutSha256Digest sha256}) {
    for (final asset in assetManifest.assets) {
      final bytes = _assetBytes[asset.id]!;
      if (bytes.length != asset.byteLength) {
        throw FormatException('Asset ${asset.id} byte length does not match its manifest.');
      }
      final expected = asset.sha256;
      if (expected != null) {
        final actual = sha256(bytes);
        if (actual.toLowerCase() != expected.toLowerCase()) {
          throw FormatException('Asset ${asset.id} SHA-256 digest does not match.');
        }
      }
    }
  }

  factory DigitPortablePackage.fromIndexJson(
    String source, {
    required Map<String, List<int>> assetBytes,
  }) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('A portable package index must be a JSON object.');
    }
    final root = _stringMap(decoded, 'package');
    if (root['schema'] != layoutPortablePackageSchema) {
      throw FormatException('Expected schema $layoutPortablePackageSchema.');
    }
    final version = root['schemaVersion'];
    if (version is! int) {
      throw const FormatException('schemaVersion must be an integer.');
    }
    if (version != layoutPortablePackageSchemaVersion) {
      throw UnsupportedError('Unsupported portable package version: $version');
    }
    final rawDocument = root['document'];
    final rawManifest = root['assetManifest'];
    final rawUsages = root['assetUsages'];
    if (rawDocument is! Map || rawManifest is! Map || rawUsages is! List) {
      throw const FormatException('Package document, assetManifest and assetUsages are required.');
    }
    final document = CanonicalLayoutCodec.decode(_stringMap(rawDocument, 'document'));
    final manifest = LayoutAssetManifest.fromJson(_stringMap(rawManifest, 'assetManifest'));
    final usages = rawUsages.map((raw) {
      if (raw is! Map) throw const FormatException('Each asset usage must be an object.');
      return DigitAssetUsage.fromJson(_stringMap(raw, 'asset usage'));
    });
    try {
      return DigitPortablePackage(
        document: document,
        assetManifest: manifest,
        assetBytes: assetBytes,
        assetUsages: usages,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid portable package: $error');
    }
  }
}

Map<String, List<int>> _copyBytes(Map<String, List<int>> source) {
  for (final entry in source.entries) {
    if (entry.value.any((byte) => byte < 0 || byte > 255)) {
      throw ArgumentError('Asset ${entry.key} contains a value outside the byte range.');
    }
  }
  return Map.unmodifiable({
    for (final entry in source.entries)
      entry.key: List<int>.unmodifiable(entry.value),
  });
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


/// Backward-compatible Layout names for existing consumers.
typedef LayoutAssetUsage = DigitAssetUsage;
typedef LayoutPortablePackage = DigitPortablePackage;

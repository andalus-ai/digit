import 'digit_asset_metadata.dart';

/// Strict JSON codec for the domain-neutral layout asset manifest record.
abstract final class DigitAssetMetadataCodec {
  static Map<String, Object?> encode(LayoutAssetMetadata metadata) {
    metadata.validated();
    return {
      'reference': metadata.reference.toJson(),
      'kind': metadata.kind.name,
      'mimeType': metadata.mimeType,
      'byteLength': metadata.byteLength,
      'sha256': metadata.sha256.toLowerCase(),
      'ownerScope': metadata.ownerScope.name,
      'ownerId': metadata.ownerId,
      'displayName': metadata.displayName,
      'description': metadata.description,
      'width': metadata.width,
      'height': metadata.height,
      'license': metadata.license == null ? null : {
        'identifier': metadata.license!.identifier,
        'name': metadata.license!.name,
        'attribution': metadata.license!.attribution,
        'termsUri': metadata.license!.termsUri,
      },
      'provenance': metadata.provenance == null ? null : {
        'source': metadata.provenance!.source,
        'creator': metadata.provenance!.creator,
        'sourceUri': metadata.provenance!.sourceUri,
        'acquiredAtUtc': metadata.provenance!.acquiredAtUtc?.toUtc().toIso8601String(),
      },
      'variants': [
        for (final item in metadata.variants) {
          'id': item.id,
          'mimeType': item.mimeType,
          'byteLength': item.byteLength,
          'sha256': item.sha256.toLowerCase(),
          'width': item.width,
          'height': item.height,
        },
      ],
      'createdAtUtc': metadata.createdAtUtc?.toUtc().toIso8601String(),
      'updatedAtUtc': metadata.updatedAtUtc?.toUtc().toIso8601String(),
    };
  }

  static LayoutAssetMetadata decode(Map<String, Object?> json) {
    final kind = _enumValue(LayoutAssetKind.values, json['kind'], 'kind');
    final scope = _enumValue(LayoutAssetOwnerScope.values, json['ownerScope'], 'ownerScope');
    final licenseJson = _optionalMap(json['license']);
    final provenanceJson = _optionalMap(json['provenance']);
    final variantsJson = json['variants'];
    if (variantsJson is! List) {
      throw const FormatException('Expected "variants" to be an array.');
    }
    final metadata = LayoutAssetMetadata(
      reference: DigitAssetVersionReference.fromJson(_map(json['reference'])),
      kind: kind,
      mimeType: _requiredString(json, 'mimeType'),
      byteLength: _requiredInt(json, 'byteLength'),
      sha256: _requiredString(json, 'sha256'),
      ownerScope: scope,
      ownerId: _optionalString(json, 'ownerId'),
      displayName: _optionalString(json, 'displayName'),
      description: _optionalString(json, 'description'),
      width: _optionalInt(json, 'width'),
      height: _optionalInt(json, 'height'),
      license: licenseJson == null ? null : LayoutAssetLicense(
        identifier: _requiredString(licenseJson, 'identifier'),
        name: _optionalString(licenseJson, 'name'),
        attribution: _optionalString(licenseJson, 'attribution'),
        termsUri: _optionalString(licenseJson, 'termsUri'),
      ),
      provenance: provenanceJson == null ? null : LayoutAssetProvenance(
        source: _optionalString(provenanceJson, 'source'),
        creator: _optionalString(provenanceJson, 'creator'),
        sourceUri: _optionalString(provenanceJson, 'sourceUri'),
        acquiredAtUtc: _optionalDate(provenanceJson, 'acquiredAtUtc'),
      ),
      variants: variantsJson.map((value) {
        final item = _map(value);
        return LayoutAssetVariant(
          id: _requiredString(item, 'id'),
          mimeType: _requiredString(item, 'mimeType'),
          byteLength: _requiredInt(item, 'byteLength'),
          sha256: _requiredString(item, 'sha256'),
          width: _optionalInt(item, 'width'),
          height: _optionalInt(item, 'height'),
        );
      }),
      createdAtUtc: _optionalDate(json, 'createdAtUtc'),
      updatedAtUtc: _optionalDate(json, 'updatedAtUtc'),
    );
    return metadata.validated();
  }
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, String field) {
  if (raw is String) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
  }
  throw FormatException('Unknown or invalid "$field".');
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return value.cast<String, Object?>();
  throw const FormatException('Expected an object.');
}

Map<String, Object?>? _optionalMap(Object? value) =>
    value == null ? null : _map(value);

String? _optionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Expected "$key" to be a string or null.');
}

int? _optionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  throw FormatException('Expected "$key" to be an integer or null.');
}

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('Expected "$key" to be an integer.');
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Expected "$key" to be a non-empty string.');
}

DateTime? _optionalDate(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) {
    try {
      return DateTime.parse(value).toUtc();
    } on FormatException {
      throw FormatException('Expected "$key" to be an ISO-8601 timestamp.');
    }
  }
  throw FormatException('Expected "$key" to be a timestamp string or null.');
}


/// Backward-compatible Layout codec name for existing consumers.
typedef LayoutAssetMetadataCodec = DigitAssetMetadataCodec;

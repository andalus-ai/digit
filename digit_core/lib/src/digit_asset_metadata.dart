/// Domain-neutral, versioned metadata for reusable layout assets.
///
/// Binary bytes are deliberately not stored here. A host resolves
/// [DigitAssetVersionReference] through its authorized asset repository.
enum DigitAssetKind { image, vector, shape, texture, model3d, font, other }

enum DigitAssetOwnerScope { system, workspace, personal }

/// Unambiguous public alias for the version pin used by shape definitions.
/// The legacy manifest reference has a separate public type with the same
/// historical name, so new extension APIs should prefer this alias.
typedef LayoutMetadataAssetReference = DigitAssetVersionReference;

class DigitAssetVersionReference {
  const DigitAssetVersionReference({required this.assetId, required this.version});

  final String assetId;
  final int version;

  void validate() {
    if (assetId.trim().isEmpty || version <= 0) {
      throw ArgumentError('Asset references require a non-empty ID and positive version.');
    }
  }

  Map<String, Object?> toJson() => {
        'assetId': assetId,
        'version': version,
      };

  factory DigitAssetVersionReference.fromJson(Map<String, Object?> json) {
    final value = DigitAssetVersionReference(
      assetId: _requiredString(json, 'assetId'),
      version: _requiredInt(json, 'version'),
    );
    value.validate();
    return value;
  }
}

class DigitAssetProvenance {
  const DigitAssetProvenance({
    this.source,
    this.creator,
    this.sourceUri,
    this.acquiredAtUtc,
  });

  final String? source;
  final String? creator;
  /// Informational provenance only; never fetch this URI without host policy.
  final String? sourceUri;
  final DateTime? acquiredAtUtc;
}

class DigitAssetLicense {
  const DigitAssetLicense({
    required this.identifier,
    this.name,
    this.attribution,
    this.termsUri,
  });

  final String identifier;
  final String? name;
  final String? attribution;
  final String? termsUri;
}

class DigitAssetVariant {
  const DigitAssetVariant({
    required this.id,
    required this.mimeType,
    required this.byteLength,
    required this.sha256,
    this.width,
    this.height,
  });

  final String id;
  final String mimeType;
  final int byteLength;
  final String sha256;
  final int? width;
  final int? height;

  void validate() {
    if (id.trim().isEmpty || mimeType.trim().isEmpty || byteLength < 0 ||
        !_isSha256(sha256)) {
      throw ArgumentError('Asset variants require identity, MIME type, byte length and SHA-256.');
    }
    _validateDimensions(width, height);
  }
}

/// Immutable descriptive record; storage and authorization remain host-owned.
class DigitAssetMetadata {
  DigitAssetMetadata({
    required this.reference,
    required this.kind,
    required this.mimeType,
    required this.byteLength,
    required this.sha256,
    required this.ownerScope,
    this.ownerId,
    this.displayName,
    this.description,
    this.width,
    this.height,
    this.license,
    this.provenance,
    Iterable<DigitAssetVariant> variants = const [],
    this.createdAtUtc,
    this.updatedAtUtc,
  }) : variants = List.unmodifiable(variants);

  final DigitAssetVersionReference reference;
  final DigitAssetKind kind;
  final String mimeType;
  final int byteLength;
  final String sha256;
  final DigitAssetOwnerScope ownerScope;
  /// Required for workspace/personal scope; must be null for system scope.
  final String? ownerId;
  final String? displayName;
  final String? description;
  final int? width;
  final int? height;
  final DigitAssetLicense? license;
  final DigitAssetProvenance? provenance;
  final List<DigitAssetVariant> variants;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;

  DigitAssetMetadata validated() {
    reference.validate();
    if (mimeType.trim().isEmpty || byteLength < 0 || !_isSha256(sha256)) {
      throw ArgumentError('Asset metadata requires MIME type, non-negative byte length and SHA-256.');
    }
    if (ownerScope == DigitAssetOwnerScope.system && ownerId != null) {
      throw ArgumentError('System assets cannot have a workspace or personal owner ID.');
    }
    if (ownerScope != DigitAssetOwnerScope.system &&
        (ownerId == null || ownerId!.trim().isEmpty)) {
      throw ArgumentError('Workspace and personal assets require an owner ID.');
    }
    _validateDimensions(width, height);
    final variantIds = <String>{};
    for (final variant in variants) {
      variant.validate();
      if (!variantIds.add(variant.id)) {
        throw ArgumentError('Asset variant IDs must be unique.');
      }
    }
    if (createdAtUtc != null && updatedAtUtc != null &&
        updatedAtUtc!.isBefore(createdAtUtc!)) {
      throw ArgumentError('Asset update time cannot precede creation time.');
    }
    return this;
  }
}

bool _isSha256(String value) => RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(value);

void _validateDimensions(int? width, int? height) {
  if ((width == null) != (height == null) ||
      (width != null && (width <= 0 || height! <= 0))) {
    throw ArgumentError('Asset dimensions must be both absent or positive.');
  }
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Expected "$key" to be a non-empty string.');
}

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('Expected "$key" to be an integer.');
}


/// Backward-compatible Layout names for existing consumers.
typedef LayoutAssetKind = DigitAssetKind;
typedef LayoutAssetOwnerScope = DigitAssetOwnerScope;
typedef LayoutAssetReference = DigitAssetVersionReference;
typedef LayoutAssetProvenance = DigitAssetProvenance;
typedef LayoutAssetLicense = DigitAssetLicense;
typedef LayoutAssetVariant = DigitAssetVariant;
typedef LayoutAssetMetadata = DigitAssetMetadata;


/// Backward-compatible Layout names for existing consumers.
typedef LayoutMetadataAssetReference = DigitAssetVersionReference;

/// Stable, domain-neutral reference to an external layout asset.
///
/// This record describes metadata only. It never embeds bytes, filesystem
/// paths, signed URLs, credentials or storage-provider identifiers.
final class DigitAssetReference {
  DigitAssetReference({
    required this.id,
    required this.kind,
    required this.mimeType,
    required this.fileName,
    required this.byteLength,
    this.sha256,
    this.width,
    this.height,
  }) {
    _requireNonBlank(id, 'id');
    _requireNonBlank(kind, 'kind');
    _requireNonBlank(fileName, 'fileName');
    if (!_mimePattern.hasMatch(mimeType)) {
      throw ArgumentError.value(mimeType, 'mimeType', 'Expected a MIME type.');
    }
    if (fileName.contains('/') ||
        fileName.contains(r'\') ||
        fileName.contains('..') ||
        fileName.codeUnits.any((unit) => unit < 32 || unit == 127)) {
      throw ArgumentError.value(
        fileName,
        'fileName',
        'Must be a safe display filename.',
      );
    }
    if (byteLength <= 0) {
      throw ArgumentError.value(byteLength, 'byteLength', 'Must be positive.');
    }
    if (sha256 != null && !_sha256Pattern.hasMatch(sha256!)) {
      throw ArgumentError.value(
        sha256,
        'sha256',
        'Must be a 64-character SHA-256 hex digest.',
      );
    }
    if ((width == null) != (height == null)) {
      throw ArgumentError(
        'width and height must either both be supplied or both be absent.',
      );
    }
    if (width != null && (width! <= 0 || height! <= 0)) {
      throw ArgumentError('Asset dimensions must be positive.');
    }
  }

  static final _mimePattern = RegExp(
    r'^[a-zA-Z0-9!#$&^_.+-]+/[a-zA-Z0-9!#$&^_.+-]+$',
  );
  static final _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

  final String id;

  /// Open extension-owned classification, e.g. image, svg, font, model3d.
  final String kind;
  final String mimeType;

  /// Display name only; never interpreted as a storage path.
  final String fileName;
  final int byteLength;
  final String? sha256;
  final int? width;
  final int? height;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind,
    'mimeType': mimeType,
    'fileName': fileName,
    'byteLength': byteLength,
    if (sha256 != null) 'sha256': sha256,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
  };

  factory DigitAssetReference.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final kind = json['kind'];
    final mimeType = json['mimeType'];
    final fileName = json['fileName'];
    final byteLength = json['byteLength'];
    final sha256 = json['sha256'];
    final width = json['width'];
    final height = json['height'];
    if (id is! String ||
        kind is! String ||
        mimeType is! String ||
        fileName is! String) {
      throw const FormatException(
        'Asset id, kind, mimeType and fileName must be strings.',
      );
    }
    if (byteLength is! int) {
      throw const FormatException('Asset byteLength must be an integer.');
    }
    if (sha256 != null && sha256 is! String) {
      throw const FormatException('Asset sha256 must be a string.');
    }
    if (width != null && width is! int || height != null && height is! int) {
      throw const FormatException('Asset dimensions must be integers.');
    }
    try {
      return DigitAssetReference(
        id: id,
        kind: kind,
        mimeType: mimeType,
        fileName: fileName,
        byteLength: byteLength,
        sha256: sha256 as String?,
        width: width as int?,
        height: height as int?,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid asset reference: $error');
    }
  }
}

void _requireNonBlank(String value, String field) {
  if (value.trim().isEmpty) throw ArgumentError.value(value, field);
}


/// Backward-compatible Layout names for existing consumers.
typedef LayoutAssetReference = DigitAssetReference;

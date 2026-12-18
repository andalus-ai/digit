/// Safe, platform-neutral policy contracts for layout image/vector ingestion.
///
/// This package does not decode bytes or sanitize SVG. A trusted host adapter
/// must inspect the actual file signature, decode dimensions with bounded
/// resource use, sanitize SVG, scan content and only then construct an
/// inspection for this policy to evaluate.
enum DigitAssetImportFormat { png, jpeg, webp, svg }

class DigitAssetImportLimits {
  const DigitAssetImportLimits({
    this.maxFileBytes = 20 * 1024 * 1024,
    this.maxRasterDimension = 12000,
    this.maxRasterPixels = 40 * 1000 * 1000,
    this.maxSvgBytes = 2 * 1024 * 1024,
  });

  final int maxFileBytes;
  final int maxRasterDimension;
  final int maxRasterPixels;
  final int maxSvgBytes;

  void validate() {
    if (maxFileBytes <= 0 ||
        maxRasterDimension <= 0 ||
        maxRasterPixels <= 0 ||
        maxSvgBytes <= 0 ||
        maxSvgBytes > maxFileBytes) {
      throw ArgumentError('Import limits must be positive and SVG limit cannot exceed file limit.');
    }
  }
}

/// Facts produced by a trusted byte-inspection/sanitization adapter.
///
/// Never populate this directly from a user-supplied MIME type or document
/// metadata. [detectedMimeType] must come from signature/content inspection.
class DigitAssetImportInspection {
  const DigitAssetImportInspection({
    required this.detectedMimeType,
    required this.byteLength,
    this.width,
    this.height,
    this.svgSanitized = false,
    this.svgHasActiveContent = false,
    this.svgHasExternalReferences = false,
  });

  final String detectedMimeType;
  final int byteLength;
  final int? width;
  final int? height;
  final bool svgSanitized;
  final bool svgHasActiveContent;
  final bool svgHasExternalReferences;
}

class DigitAssetImportAssessment {
  const DigitAssetImportAssessment({
    required this.format,
    required this.mimeType,
    required this.byteLength,
    this.width,
    this.height,
  });

  final DigitAssetImportFormat format;
  final String mimeType;
  final int byteLength;
  final int? width;
  final int? height;

  int? get pixelCount => width == null || height == null ? null : width! * height!;
  double? get aspectRatio => width == null || height == null ? null : width! / height!;
}

/// Validates inspected metadata against conservative import resource limits.
///
/// The host remains responsible for byte hashing, signature inspection,
/// decompression-bomb-safe decoding, SVG parsing/sanitization, malware
/// scanning, authorization, quotas, storage and delivery.
class DigitAssetImportPolicy {
  DigitAssetImportPolicy({
    this.limits = const DigitAssetImportLimits(),
  }) {
    limits.validate();
  }

  final DigitAssetImportLimits limits;

  DigitAssetImportAssessment assess(DigitAssetImportInspection inspection) {
    final mime = inspection.detectedMimeType.trim().toLowerCase();
    final format = switch (mime) {
      'image/png' => DigitAssetImportFormat.png,
      'image/jpeg' => DigitAssetImportFormat.jpeg,
      'image/webp' => DigitAssetImportFormat.webp,
      'image/svg+xml' => DigitAssetImportFormat.svg,
      _ => throw FormatException('Unsupported image/vector MIME type: $mime'),
    };

    if (inspection.byteLength <= 0 ||
        inspection.byteLength > limits.maxFileBytes) {
      throw FormatException('Asset byte length is outside the configured import limit.');
    }

    if (format == DigitAssetImportFormat.svg) {
      if (inspection.byteLength > limits.maxSvgBytes) {
        throw FormatException('SVG exceeds the configured SVG byte limit.');
      }
      final width = inspection.width;
      final height = inspection.height;
      final svgHeight = height ?? 0;
      if ((width == null) != (height == null) ||
          (width != null &&
              (width <= 0 ||
                  svgHeight <= 0 ||
                  width > limits.maxRasterDimension ||
                  svgHeight > limits.maxRasterDimension ||
                  width > limits.maxRasterPixels ~/ svgHeight))) {
        throw FormatException('SVG intrinsic dimensions exceed configured resource limits.');
      }
      if (!inspection.svgSanitized ||
          inspection.svgHasActiveContent ||
          inspection.svgHasExternalReferences) {
        throw FormatException('SVG must be sanitized and contain no active content or external references.');
      }
      return DigitAssetImportAssessment(
        format: format,
        mimeType: mime,
        byteLength: inspection.byteLength,
        width: width,
        height: height,
      );
    }

    final width = inspection.width;
    final height = inspection.height;
    if (width == null || height == null || width <= 0 || height <= 0) {
      throw FormatException('Raster images require positive inspected dimensions.');
    }
    if (width > limits.maxRasterDimension ||
        height > limits.maxRasterDimension ||
        width > limits.maxRasterPixels ~/ height) {
      throw FormatException('Raster dimensions exceed configured resource limits.');
    }
    return DigitAssetImportAssessment(
      format: format,
      mimeType: mime,
      byteLength: inspection.byteLength,
      width: width,
      height: height,
    );
  }
}

enum DigitAssetPreviewFit { contain, cover }

/// Host-neutral instructions for generating a bounded preview variant.
///
/// The preview generator must decode with the same resource protections as
/// import, preserve aspect ratio, strip metadata where appropriate, and write
/// the result as a separately hashed immutable asset variant.
class DigitAssetPreviewSpec {
  const DigitAssetPreviewSpec({
    required this.id,
    this.maxWidth = 512,
    this.maxHeight = 512,
    this.outputMimeType = 'image/webp',
    this.fit = DigitAssetPreviewFit.contain,
    this.quality = 82,
  });

  final String id;
  final int maxWidth;
  final int maxHeight;
  final String outputMimeType;
  final DigitAssetPreviewFit fit;
  final int quality;

  void validate() {
    if (id.trim().isEmpty ||
        maxWidth <= 0 ||
        maxHeight <= 0 ||
        (outputMimeType != 'image/webp' && outputMimeType != 'image/png') ||
        quality < 1 ||
        quality > 100) {
      throw ArgumentError('Invalid layout asset preview specification.');
    }
  }
}

/// Standard preview renditions shared by asset-library and editor hosts.
abstract final class DigitAssetPreviewPresets {
  static const thumbnail = DigitAssetPreviewSpec(
    id: 'thumbnail',
    maxWidth: 160,
    maxHeight: 160,
    quality: 78,
  );
  static const editorPreview = DigitAssetPreviewSpec(
    id: 'editor-preview',
    maxWidth: 1024,
    maxHeight: 1024,
    quality: 84,
  );
  static const highDensityPreview = DigitAssetPreviewSpec(
    id: 'editor-preview-2x',
    maxWidth: 2048,
    maxHeight: 2048,
    quality: 86,
  );
}


/// Backward-compatible Layout names for existing consumers.
typedef LayoutAssetImportFormat = DigitAssetImportFormat;
typedef LayoutAssetImportLimits = DigitAssetImportLimits;
typedef LayoutAssetImportInspection = DigitAssetImportInspection;
typedef LayoutAssetImportAssessment = DigitAssetImportAssessment;
typedef LayoutAssetImportPolicy = DigitAssetImportPolicy;
typedef LayoutAssetPreviewFit = DigitAssetPreviewFit;
typedef LayoutAssetPreviewSpec = DigitAssetPreviewSpec;

typedef LayoutAssetPreviewPresets = DigitAssetPreviewPresets;

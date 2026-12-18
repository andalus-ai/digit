import 'dart:convert';
import 'dart:math' as math;

/// Framework-neutral image placement and canvas background contracts.
///
/// These values are presentation metadata only. They contain immutable asset
/// identity/version references, never bytes, URLs, paths or ImageProvider
/// instances. Hosts resolve assets before rendering; CustomPainter stays sync.
/// A physical-scale calibration measured against two points in an image.
///
/// Endpoints are normalized source-image coordinates, so calibration remains
/// independent of editor zoom, node bounds and Restaurant floor scale.
/// Source pixel dimensions are captured from trusted image inspection for the
/// exact asset version being calibrated.
final class DigitImageCalibration {
  const DigitImageCalibration({
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
    required this.knownDistanceMm,
    required this.sourcePixelWidth,
    required this.sourcePixelHeight,
  });

  final double startX;
  final double startY;
  final double endX;
  final double endY;
  final double knownDistanceMm;
  final int sourcePixelWidth;
  final int sourcePixelHeight;

  LayoutImageCalibration validated() {
    final coordinates = [startX, startY, endX, endY];
    if (coordinates.any((v) => !v.isFinite || v < 0 || v > 1)) {
      throw ArgumentError('Calibration endpoints must be normalized to 0..1.');
    }
    if (!knownDistanceMm.isFinite || knownDistanceMm <= 0 ||
        sourcePixelWidth <= 0 || sourcePixelHeight <= 0) {
      throw ArgumentError('Calibration requires positive physical distance and source dimensions.');
    }
    if (sourcePixelDistance <= 0) {
      throw ArgumentError('Calibration endpoints must be distinct.');
    }
    return this;
  }

  double get sourcePixelDistance {
    final dx = (endX - startX) * sourcePixelWidth;
    final dy = (endY - startY) * sourcePixelHeight;
    return _hypot(dx, dy);
  }

  /// Physical millimetres represented by one source pixel.
  double get millimetresPerPixel =>
      validated().knownDistanceMm / sourcePixelDistance;

  double millimetresForPixels(double pixels) {
    if (!pixels.isFinite || pixels < 0) {
      throw ArgumentError.value(pixels, 'pixels', 'Must be finite and non-negative.');
    }
    return pixels * millimetresPerPixel;
  }

  double pixelsForMillimetres(double millimetres) {
    if (!millimetres.isFinite || millimetres < 0) {
      throw ArgumentError.value(millimetres, 'millimetres', 'Must be finite and non-negative.');
    }
    return millimetres / millimetresPerPixel;
  }

  /// Physical width and height of the complete source rendition.
  ///
  /// Crop is intentionally excluded: this is the size of the original image,
  /// not the currently visible crop window.
  LayoutImagePhysicalDimensions get physicalDimensions {
    validated();
    return LayoutImagePhysicalDimensions(
      widthMm: millimetresForPixels(sourcePixelWidth.toDouble()),
      heightMm: millimetresForPixels(sourcePixelHeight.toDouble()),
    ).validated();
  }

  Map<String, Object?> toJson() => {
        'startX': startX,
        'startY': startY,
        'endX': endX,
        'endY': endY,
        'knownDistanceMm': knownDistanceMm,
        'sourcePixelWidth': sourcePixelWidth,
        'sourcePixelHeight': sourcePixelHeight,
      };

  factory LayoutImageCalibration.fromJson(Map<String, Object?> json) =>
      LayoutImageCalibration(
        startX: _requiredNumber(json, 'startX'),
        startY: _requiredNumber(json, 'startY'),
        endX: _requiredNumber(json, 'endX'),
        endY: _requiredNumber(json, 'endY'),
        knownDistanceMm: _requiredNumber(json, 'knownDistanceMm'),
        sourcePixelWidth: _requiredInt(json, 'sourcePixelWidth'),
        sourcePixelHeight: _requiredInt(json, 'sourcePixelHeight'),
      ).validated();
}


/// Physical dimensions derived from the complete calibrated source image.
final class DigitImagePhysicalDimensions {
  const DigitImagePhysicalDimensions({
    required this.widthMm,
    required this.heightMm,
  });

  final double widthMm;
  final double heightMm;

  double get aspectRatio => widthMm / heightMm;

  LayoutImagePhysicalDimensions validated() {
    if (!widthMm.isFinite || !heightMm.isFinite ||
        widthMm <= 0 || heightMm <= 0) {
      throw ArgumentError('Physical image dimensions must be finite and positive.');
    }
    return this;
  }
}

double _hypot(double x, double y) {
  // Scale before squaring to avoid overflow for large source dimensions.
  final scale = x.abs() > y.abs() ? x.abs() : y.abs();
  if (scale == 0) return 0;
  final sx = x / scale;
  final sy = y / scale;
  return scale * math.sqrt(sx * sx + sy * sy);
}

enum LayoutImageFit { contain, cover, fill }

enum LayoutBackgroundKind { solid, linearGradient, pattern, image }

enum LayoutBackgroundPattern { grid, dots, diagonal }

final class DigitAssetVersionRef {
  const DigitAssetVersionRef({required this.assetId, required this.version});

  final String assetId;
  final int version;

  LayoutAssetVersionRef validated() {
    if (assetId.trim().isEmpty || version <= 0) {
      throw ArgumentError('Asset version reference requires an ID and positive version.');
    }
    return this;
  }

  Map<String, Object?> toJson() => {'assetId': assetId, 'version': version};

  factory LayoutAssetVersionRef.fromJson(Map<String, Object?> json) =>
      LayoutAssetVersionRef(
        assetId: _requiredString(json, 'assetId'),
        version: _requiredInt(json, 'version'),
      ).validated();
}

/// A normalized source rectangle; values are fractions of the original image.
final class DigitNormalizedCrop {
  const DigitNormalizedCrop({
    this.left = 0,
    this.top = 0,
    this.width = 1,
    this.height = 1,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  LayoutNormalizedCrop validated() {
    final values = [left, top, width, height];
    if (values.any((value) => !value.isFinite) ||
        left < 0 || top < 0 || width <= 0 || height <= 0 ||
        left + width > 1 || top + height > 1) {
      throw ArgumentError('Crop must be a finite positive rectangle inside normalized image bounds.');
    }
    return this;
  }

  Map<String, Object?> toJson() => {
        'left': left, 'top': top, 'width': width, 'height': height,
      };

  factory LayoutNormalizedCrop.fromJson(Map<String, Object?> json) =>
      LayoutNormalizedCrop(
        left: _requiredNumber(json, 'left'),
        top: _requiredNumber(json, 'top'),
        width: _requiredNumber(json, 'width'),
        height: _requiredNumber(json, 'height'),
      ).validated();
}

/// Persistent presentation properties for one placed image node.
///
/// Node geometry remains in LayoutNode.geometry. Rotation is in degrees and
/// is applied around the node center by the renderer. Crop coordinates are
/// normalized against the source rendition, not world-space dimensions.
final class DigitImagePlacement {
  const DigitImagePlacement({
    required this.asset,
    this.fit = LayoutImageFit.contain,
    this.crop = const LayoutNormalizedCrop(),
    this.opacity = 1,
    this.rotationDegrees = 0,
    this.flipHorizontal = false,
    this.flipVertical = false,
    this.includeInExport = true,
    this.calibration,
  });

  final LayoutAssetVersionRef asset;
  final LayoutImageFit fit;
  final LayoutNormalizedCrop crop;
  final double opacity;
  final double rotationDegrees;
  final bool flipHorizontal;
  final bool flipVertical;
  final bool includeInExport;
  /// Optional scale calibration for this exact immutable source asset version.
  final LayoutImageCalibration? calibration;

  LayoutImagePlacement validated() {
    asset.validated();
    crop.validated();
    calibration?.validated();
    if (!opacity.isFinite || opacity < 0 || opacity > 1 ||
        !rotationDegrees.isFinite) {
      throw ArgumentError('Image opacity must be 0..1 and rotation must be finite.');
    }
    return this;
  }

  Map<String, Object?> toJson() => {
        'asset': asset.toJson(),
        'fit': fit.name,
        'crop': crop.toJson(),
        'opacity': opacity,
        'rotationDegrees': rotationDegrees,
        'flipHorizontal': flipHorizontal,
        'flipVertical': flipVertical,
        'includeInExport': includeInExport,
        if (calibration != null) 'calibration': calibration!.toJson(),
      };

  factory LayoutImagePlacement.fromJson(Map<String, Object?> json) {
    final rawAsset = _requiredMap(json, 'asset');
    final rawCrop = _requiredMap(json, 'crop');
    return LayoutImagePlacement(
      asset: LayoutAssetVersionRef.fromJson(rawAsset),
      fit: _enumValue(LayoutImageFit.values, json['fit'], 'fit'),
      crop: LayoutNormalizedCrop.fromJson(rawCrop),
      opacity: _requiredNumber(json, 'opacity'),
      rotationDegrees: _requiredNumber(json, 'rotationDegrees'),
      flipHorizontal: _requiredBool(json, 'flipHorizontal'),
      flipVertical: _requiredBool(json, 'flipVertical'),
      includeInExport: _requiredBool(json, 'includeInExport'),
      calibration: json['calibration'] == null
          ? null
          : LayoutImageCalibration.fromJson(_asStringMap(json['calibration'], 'calibration')),
    ).validated();
  }
}

final class DigitGradientStop {
  const DigitGradientStop({required this.position, required this.colorArgb});

  final double position;
  /// Platform-neutral ARGB color integer.
  final int colorArgb;

  LayoutGradientStop validated() {
    if (!position.isFinite || position < 0 || position > 1) {
      throw ArgumentError('Gradient stop position must be between 0 and 1.');
    }
    _validateArgb(colorArgb, 'colorArgb');
    return this;
  }

  Map<String, Object?> toJson() => {
        'position': position, 'colorArgb': colorArgb,
      };

  factory LayoutGradientStop.fromJson(Map<String, Object?> json) =>
      LayoutGradientStop(
        position: _requiredNumber(json, 'position'),
        colorArgb: _requiredInt(json, 'colorArgb'),
      ).validated();
}

/// One canvas/floor background. It is independent of LayoutNode draw order.
///
/// Color values use ARGB integers so core has no Flutter Color dependency.
/// Image backgrounds use an immutable asset version and explicit crop/fit.
final class DigitCanvasBackground {
  DigitCanvasBackground({
    required this.kind,
    this.colorArgb,
    Iterable<LayoutGradientStop> gradientStops = const [],
    this.gradientAngleDegrees = 0,
    this.pattern = LayoutBackgroundPattern.grid,
    this.patternSpacing = 24,
    this.patternColorArgb = 0x33222222,
    this.imageAsset,
    this.imageFit = LayoutImageFit.cover,
    this.imageCrop = const LayoutNormalizedCrop(),
    this.imageOpacity = 1,
    this.includeInExport = true,
  }) : gradientStops = List.unmodifiable(gradientStops);

  final LayoutBackgroundKind kind;
  final int? colorArgb;
  final List<LayoutGradientStop> gradientStops;
  final double gradientAngleDegrees;
  final LayoutBackgroundPattern pattern;
  final double patternSpacing;
  final int patternColorArgb;
  final LayoutAssetVersionRef? imageAsset;
  final LayoutImageFit imageFit;
  final LayoutNormalizedCrop imageCrop;
  final double imageOpacity;
  final bool includeInExport;

  LayoutCanvasBackground validated() {
    switch (kind) {
      case LayoutBackgroundKind.solid:
        if (colorArgb == null) throw ArgumentError('Solid background requires colorArgb.');
        _validateArgb(colorArgb!, 'colorArgb');
        break;
      case LayoutBackgroundKind.linearGradient:
        if (gradientStops.length < 2 ||
            gradientStops.any((stop) => stop.position < 0 || stop.position > 1) ||
            !gradientAngleDegrees.isFinite) {
          throw ArgumentError('Gradient background requires at least two valid stops and a finite angle.');
        }
        var previousPosition = -1.0;
        for (final stop in gradientStops) {
          stop.validated();
          if (stop.position < previousPosition) {
            throw ArgumentError('Gradient stops must be ordered by position.');
          }
          previousPosition = stop.position;
        }
        break;
      case LayoutBackgroundKind.pattern:
        if (!patternSpacing.isFinite || patternSpacing <= 0) {
          throw ArgumentError('Pattern spacing must be finite and positive.');
        }
        _validateArgb(patternColorArgb, 'patternColorArgb');
        break;
      case LayoutBackgroundKind.image:
        if (imageAsset == null) throw ArgumentError('Image background requires an asset reference.');
        imageAsset!.validated();
        imageCrop.validated();
        if (!imageOpacity.isFinite || imageOpacity < 0 || imageOpacity > 1) {
          throw ArgumentError('Image background opacity must be between 0 and 1.');
        }
        break;
    }
    return this;
  }

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        if (colorArgb != null) 'colorArgb': colorArgb,
        'gradientStops': gradientStops.map((stop) => stop.toJson()).toList(),
        'gradientAngleDegrees': gradientAngleDegrees,
        'pattern': pattern.name,
        'patternSpacing': patternSpacing,
        'patternColorArgb': patternColorArgb,
        if (imageAsset != null) 'imageAsset': imageAsset!.toJson(),
        'imageFit': imageFit.name,
        'imageCrop': imageCrop.toJson(),
        'imageOpacity': imageOpacity,
        'includeInExport': includeInExport,
      };

  factory LayoutCanvasBackground.fromJson(Map<String, Object?> json) {
    final rawStops = json['gradientStops'];
    if (rawStops is! List) throw const FormatException('gradientStops must be an array.');
    final rawImage = json['imageAsset'];
    if (rawImage != null && rawImage is! Map) {
      throw const FormatException('imageAsset must be an object.');
    }
    final rawCrop = _requiredMap(json, 'imageCrop');
    return LayoutCanvasBackground(
      kind: _enumValue(LayoutBackgroundKind.values, json['kind'], 'kind'),
      colorArgb: json['colorArgb'] == null
          ? null : _requiredInt(json, 'colorArgb'),
      gradientStops: rawStops.map((raw) =>
          LayoutGradientStop.fromJson(_asStringMap(raw, 'gradient stop'))),
      gradientAngleDegrees: _requiredNumber(json, 'gradientAngleDegrees'),
      pattern: _enumValue(LayoutBackgroundPattern.values, json['pattern'], 'pattern'),
      patternSpacing: _requiredNumber(json, 'patternSpacing'),
      patternColorArgb: _requiredInt(json, 'patternColorArgb'),
      imageAsset: rawImage == null
          ? null : LayoutAssetVersionRef.fromJson(_asStringMap(rawImage, 'imageAsset')),
      imageFit: _enumValue(LayoutImageFit.values, json['imageFit'], 'imageFit'),
      imageCrop: LayoutNormalizedCrop.fromJson(rawCrop),
      imageOpacity: _requiredNumber(json, 'imageOpacity'),
      includeInExport: _requiredBool(json, 'includeInExport'),
    ).validated();
  }
}

abstract final class DigitImagePresentationCodec {
  static String encodePlacement(LayoutImagePlacement value) =>
      jsonEncode(value.validated().toJson());

  static LayoutImagePlacement decodePlacement(String source) =>
      LayoutImagePlacement.fromJson(_decodeObject(source));

  static String encodeBackground(LayoutCanvasBackground value) =>
      jsonEncode(value.validated().toJson());

  static LayoutCanvasBackground decodeBackground(String source) =>
      LayoutCanvasBackground.fromJson(_decodeObject(source));
}

Map<String, Object?> _decodeObject(String source) {
  final value = jsonDecode(source);
  if (value is! Map) throw const FormatException('Expected a JSON object.');
  return _asStringMap(value, 'root');
}

Map<String, Object?> _requiredMap(Map<String, Object?> json, String key) =>
    _asStringMap(json[key], key);

Map<String, Object?> _asStringMap(Object? value, String label) {
  if (value is! Map) throw FormatException('$label must be an object.');
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) throw FormatException('$label keys must be strings.');
    result[entry.key as String] = entry.value;
  }
  return result;
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$key must be a nonblank string.');
  }
  return value;
}

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int) throw FormatException('$key must be an integer.');
  return value;
}

double _requiredNumber(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite) throw FormatException('$key must be finite.');
  return value.toDouble();
}

bool _requiredBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('$key must be a boolean.');
  return value;
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, String key) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('Unsupported $key: $raw');
}

void _validateArgb(int value, String field) {
  if (value < 0 || value > 0xffffffff) {
    throw ArgumentError.value(value, field, 'Expected an unsigned 32-bit ARGB color.');
  }
}
/// Backward-compatible Layout-prefixed names for existing consumers.
typedef LayoutImageCalibration = DigitImageCalibration;
typedef LayoutImagePhysicalDimensions = DigitImagePhysicalDimensions;
typedef LayoutAssetVersionRef = DigitAssetVersionRef;
typedef LayoutNormalizedCrop = DigitNormalizedCrop;
typedef LayoutImagePlacement = DigitImagePlacement;
typedef LayoutGradientStop = DigitGradientStop;
typedef LayoutCanvasBackground = DigitCanvasBackground;

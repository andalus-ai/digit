/// Renderer-neutral view and coordinate contracts for Digit.
///
/// These values describe spatial meaning and projection math only. Camera,
/// viewport, selection and renderer resources remain presentation state.
library;

enum DigitViewMode {
  plan2D,
  scene3D,
  isometric,
}

/// Units used by a spatial coordinate frame.
enum DigitCoordinateUnit {
  logicalUnit,
  meter,
  centimeter,
  millimeter,
  foot,
}

/// The default Digit world convention is right-handed, X east, Y north,
/// Z up. Existing top-left-origin 2D plan coordinates are adapted explicitly
/// by [DigitIsometricProjection] rather than reinterpreted in stored documents.
final class DigitCoordinateFrame {
  const DigitCoordinateFrame({
    required this.id,
    this.unit = DigitCoordinateUnit.logicalUnit,
    this.xAxis = 'east',
    this.yAxis = 'north',
    this.zAxis = 'up',
  });

  final String id;
  final DigitCoordinateUnit unit;
  final String xAxis;
  final String yAxis;
  final String zAxis;

  DigitCoordinateFrame validated() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Coordinate frame ID cannot be blank.');
    }
    if (xAxis != 'east' || yAxis != 'north' || zAxis != 'up') {
      throw ArgumentError(
        'Digit coordinate frames currently require X=east, Y=north, Z=up.',
      );
    }
    return this;
  }
}

/// A 2D point in projected view coordinates.
final class DigitProjectedPoint {
  const DigitProjectedPoint(this.x, this.y);

  final double x;
  final double y;

  bool get isFinite => x.isFinite && y.isFinite;

  @override
  bool operator ==(Object other) =>
      other is DigitProjectedPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// Deterministic orthographic axonometric projection for top-left-origin plans.
///
/// Input X increases east/right and input Y increases south/down on the 2D
/// plan. The adapter converts plan Y to northing internally, preserving the
/// existing 2D document convention. Elevation is positive upward. All inputs
/// use the same declared spatial unit.
final class DigitIsometricProjection {
  DigitIsometricProjection({
    this.scale = 1,
    this.axisAngleDegrees = 30,
  }) {
    if (!scale.isFinite || scale <= 0) {
      throw ArgumentError.value(scale, 'scale', 'Scale must be finite and positive.');
    }
    if (!axisAngleDegrees.isFinite ||
        axisAngleDegrees <= 0 ||
        axisAngleDegrees >= 90) {
      throw ArgumentError.value(
        axisAngleDegrees,
        'axisAngleDegrees',
        'Axis angle must be between 0 and 90 degrees.',
      );
    }
  }

  final double scale;
  final double axisAngleDegrees;

  /// Projects a top-left-origin plan coordinate and optional elevation.
  DigitProjectedPoint project({
    required double x,
    required double y,
    double elevation = 0,
  }) {
    if (!x.isFinite || !y.isFinite || !elevation.isFinite) {
      throw ArgumentError('Projection coordinates must be finite.');
    }
    final angle = axisAngleDegrees * 3.141592653589793 / 180;
    final cosine = _cos(angle);
    final sine = _sin(angle);
    return DigitProjectedPoint(
      (x - y) * cosine * scale,
      (x + y) * sine * scale - elevation * scale,
    );
  }
}

double _sin(double value) {
  // Avoid a dart:math dependency in this small projection contract.
  // Taylor expansion is sufficiently accurate for the supported angle range.
  var term = value;
  var sum = term;
  for (var n = 1; n < 9; n++) {
    term *= -value * value / ((2 * n) * (2 * n + 1));
    sum += term;
  }
  return sum;
}

double _cos(double value) {
  var term = 1.0;
  var sum = term;
  for (var n = 1; n < 9; n++) {
    term *= -value * value / ((2 * n - 1) * (2 * n));
    sum += term;
  }
  return sum;
}

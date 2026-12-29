/// Renderer-neutral volumetric value primitives for the versioned spatial model.
///
/// These values are not yet attached to [DigitNode] or canonical schema v1.
/// They establish validated 3D value semantics without changing the planar
/// document contract.
library;

import 'dart:math' as math;

/// A finite vector in Digit's right-handed X-east, Y-north, Z-up frame.
final class DigitVector3 {
  const DigitVector3(this.x, this.y, this.z);

  static const zero = DigitVector3(0, 0, 0);
  static const one = DigitVector3(1, 1, 1);

  final double x;
  final double y;
  final double z;

  bool get isFinite => x.isFinite && y.isFinite && z.isFinite;

  DigitVector3 validated({String name = 'vector'}) {
    if (!isFinite) {
      throw ArgumentError.value(this, name, 'Components must be finite.');
    }
    return this;
  }

  @override
  bool operator ==(Object other) =>
      other is DigitVector3 &&
      other.x == x &&
      other.y == y &&
      other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'DigitVector3($x, $y, $z)';
}

/// A unit quaternion using the (x, y, z, w) component convention.
///
/// Use [normalized] at input boundaries. The canonical sign is selected so
/// equivalent q and -q rotations have one stable representation.
final class DigitQuaternion {
  const DigitQuaternion(this.x, this.y, this.z, this.w);

  static const identity = DigitQuaternion(0, 0, 0, 1);

  final double x;
  final double y;
  final double z;
  final double w;

  bool get isFinite => x.isFinite && y.isFinite && z.isFinite && w.isFinite;

  double get magnitude =>
      math.sqrt(x * x + y * y + z * z + w * w);

  bool get hasCanonicalSign =>
      w > 0 ||
      (w == 0 && (x > 0 || (x == 0 && (y > 0 || (y == 0 && z >= 0)))));

  DigitQuaternion normalized() {
    if (!isFinite) {
      throw ArgumentError.value(this, 'quaternion', 'Components must be finite.');
    }
    final length = magnitude;
    if (!length.isFinite || length <= 1e-12) {
      throw ArgumentError.value(this, 'quaternion', 'Quaternion must be non-zero.');
    }
    var nx = x / length;
    var ny = y / length;
    var nz = z / length;
    var nw = w / length;

    // q and -q encode the same rotation. Choose a deterministic hemisphere.
    final negate = nw < 0 ||
        (nw == 0 && (nx < 0 ||
            (nx == 0 && (ny < 0 || (ny == 0 && nz < 0)))));
    if (negate) {
      nx = -nx;
      ny = -ny;
      nz = -nz;
      nw = -nw;
    }
    return DigitQuaternion(nx, ny, nz, nw);
  }

  DigitQuaternion validated({double tolerance = 1e-9}) {
    if (!tolerance.isFinite || tolerance < 0) {
      throw ArgumentError.value(
        tolerance,
        'tolerance',
        'Tolerance must be finite and non-negative.',
      );
    }
    normalized();
    if ((magnitude - 1).abs() > tolerance || !hasCanonicalSign) {
      throw ArgumentError.value(
        this,
        'quaternion',
        'Quaternion must be normalized and use the canonical sign.',
      );
    }
    return this;
  }

  @override
  bool operator ==(Object other) =>
      other is DigitQuaternion &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.w == w;

  @override
  int get hashCode => Object.hash(x, y, z, w);

  @override
  String toString() => 'DigitQuaternion($x, $y, $z, $w)';
}

/// Local translation, rotation and positive non-uniform scale.
///
/// This is a validated TRS value, not a matrix and not a world transform.
/// Parent composition and shear-aware reparenting are introduced with the
/// versioned spatial document operations, not approximated here.
final class DigitSpatialTransform {
  const DigitSpatialTransform({
    this.translation = DigitVector3.zero,
    this.rotation = DigitQuaternion.identity,
    this.scale = DigitVector3.one,
  });

  final DigitVector3 translation;
  final DigitQuaternion rotation;
  final DigitVector3 scale;

  DigitSpatialTransform validated() {
    translation.validated(name: 'translation');
    rotation.validated();
    scale.validated(name: 'scale');
    if (scale.x <= 0 || scale.y <= 0 || scale.z <= 0) {
      throw ArgumentError.value(
        scale,
        'scale',
        'Scale components must be finite and strictly positive.',
      );
    }
    return this;
  }

  @override
  bool operator ==(Object other) =>
      other is DigitSpatialTransform &&
      other.translation == translation &&
      other.rotation == rotation &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(translation, rotation, scale);
}

/// The spatial capability declared by one node's geometry.
enum DigitSpatialGeometryCapability { footprint, volumetric, model }

/// Authored spatial dimensions for one node.
///
/// [footprintWidth] and [footprintDepth] are required positive extents.
/// [height] is null when vertical extent is unknown or not authored; it is
/// never interpreted as zero physical clearance. Placement is represented by
/// [transform], so this value has no competing position field.
final class DigitSpatialGeometry {
  const DigitSpatialGeometry({
    required this.footprintWidth,
    required this.footprintDepth,
    this.height,
    this.capability = DigitSpatialGeometryCapability.footprint,
    this.transform = const DigitSpatialTransform(),
  });

  final double footprintWidth;
  final double footprintDepth;
  final double? height;
  final DigitSpatialGeometryCapability capability;
  final DigitSpatialTransform transform;

  DigitSpatialGeometry validated() {
    if (!footprintWidth.isFinite || footprintWidth <= 0) {
      throw ArgumentError.value(
        footprintWidth,
        'footprintWidth',
        'Footprint width must be finite and positive.',
      );
    }
    if (!footprintDepth.isFinite || footprintDepth <= 0) {
      throw ArgumentError.value(
        footprintDepth,
        'footprintDepth',
        'Footprint depth must be finite and positive.',
      );
    }
    if (height != null && (!height!.isFinite || height! <= 0)) {
      throw ArgumentError.value(
        height,
        'height',
        'Authored height must be finite and positive when supplied.',
      );
    }
    transform.validated();
    return this;
  }

  @override
  bool operator ==(Object other) =>
      other is DigitSpatialGeometry &&
      other.footprintWidth == footprintWidth &&
      other.footprintDepth == footprintDepth &&
      other.height == height &&
      other.capability == capability &&
      other.transform == transform;

  @override
  int get hashCode =>
      Object.hash(footprintWidth, footprintDepth, height, capability, transform);
}

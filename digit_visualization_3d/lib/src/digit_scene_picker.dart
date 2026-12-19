/// Geometry-space ray picking for Digit scene boxes.
///
/// Rays and boxes use Digit's right-handed X-east/Y-north/Z-up frame. This
/// utility is renderer-independent: hosts convert a screen pointer and camera
/// into a world-space ray at their renderer boundary, then use this picker to
/// resolve the nearest stable scene-node ID.
import 'dart:math' as math;

import 'digit_scene_box.dart';

final class DigitRay3 {
  const DigitRay3({
    required this.originX,
    required this.originY,
    required this.originZ,
    required this.directionX,
    required this.directionY,
    required this.directionZ,
  });

  final double originX;
  final double originY;
  final double originZ;
  final double directionX;
  final double directionY;
  final double directionZ;

  DigitRay3 validated() {
    final values = [
      originX,
      originY,
      originZ,
      directionX,
      directionY,
      directionZ,
    ];
    if (values.any((value) => !value.isFinite)) {
      throw ArgumentError('Ray origin and direction must be finite.');
    }
    if (directionX == 0 && directionY == 0 && directionZ == 0) {
      throw ArgumentError('Ray direction must be non-zero.');
    }
    return this;
  }
}

final class DigitSceneHit {
  const DigitSceneHit({
    required this.nodeId,
    required this.distance,
    required this.pointX,
    required this.pointY,
    required this.pointZ,
    required this.normalX,
    required this.normalY,
    required this.normalZ,
  });

  final String nodeId;
  final double distance;
  final double pointX;
  final double pointY;
  final double pointZ;
  final double normalX;
  final double normalY;
  final double normalZ;
}

/// Resolves the closest forward ray intersection against axis-aligned boxes.
///
/// The algorithm uses the slab method and does not depend on Flutter Scene.
/// Rotation is intentionally not part of [DigitSceneBox] yet; rotated or
/// imported mesh picking must be added only when the DTO carries authoritative
/// transforms/bounds for those assets.
abstract final class DigitScenePicker {
  static DigitSceneHit? pick({
    required DigitRay3 ray,
    required Iterable<DigitSceneBox> boxes,
    double maxDistance = double.infinity,
  }) {
    ray.validated();
    if (maxDistance <= 0 || maxDistance.isNaN) {
      throw ArgumentError.value(
        maxDistance,
        'maxDistance',
        'Maximum distance must be positive.',
      );
    }

    final directionLength = math.sqrt(
      ray.directionX * ray.directionX +
          ray.directionY * ray.directionY +
          ray.directionZ * ray.directionZ,
    );
    final dx = ray.directionX / directionLength;
    final dy = ray.directionY / directionLength;
    final dz = ray.directionZ / directionLength;

    DigitSceneHit? nearest;
    for (final box in boxes) {
      box.validated();
      final hit = _intersect(
        ray,
        dx,
        dy,
        dz,
        box,
        maxDistance,
      );
      if (hit == null) continue;
      if (nearest == null ||
          hit.distance < nearest.distance ||
          (hit.distance == nearest.distance &&
              hit.nodeId.compareTo(nearest.nodeId) < 0)) {
        nearest = hit;
      }
    }
    return nearest;
  }

  static DigitSceneHit? _intersect(
    DigitRay3 ray,
    double dx,
    double dy,
    double dz,
    DigitSceneBox box,
    double maxDistance,
  ) {
    final min = [
      box.centerX - box.width / 2,
      box.centerY - box.depth / 2,
      box.elevation,
    ];
    final max = [
      box.centerX + box.width / 2,
      box.centerY + box.depth / 2,
      box.elevation + box.height,
    ];
    final origin = [ray.originX, ray.originY, ray.originZ];
    final direction = [dx, dy, dz];

    var nearDistance = double.negativeInfinity;
    var farDistance = double.infinity;
    var nearAxis = -1;
    var nearSign = 0.0;
    var farAxis = -1;
    var farSign = 0.0;

    for (var axis = 0; axis < 3; axis++) {
      final component = direction[axis];
      if (component.abs() < 1e-12) {
        if (origin[axis] < min[axis] || origin[axis] > max[axis]) {
          return null;
        }
        continue;
      }

      var first = (min[axis] - origin[axis]) / component;
      var second = (max[axis] - origin[axis]) / component;
      var firstSign = -1.0;
      var secondSign = 1.0;
      if (first > second) {
        final swap = first;
        first = second;
        second = swap;
        final signSwap = firstSign;
        firstSign = secondSign;
        secondSign = signSwap;
      }

      if (first > nearDistance) {
        nearDistance = first;
        nearAxis = axis;
        nearSign = firstSign;
      }
      if (second < farDistance) {
        farDistance = second;
        farAxis = axis;
        farSign = secondSign;
      }
      if (nearDistance > farDistance) return null;
    }

    if (farDistance < 0) return null;
    final startsInside = nearDistance < 0;
    final distance = startsInside ? 0.0 : nearDistance;
    if (distance > maxDistance) return null;

    final axis = startsInside ? farAxis : nearAxis;
    final sign = startsInside ? farSign : nearSign;
    final normal = [0.0, 0.0, 0.0];
    if (axis >= 0) normal[axis] = sign;

    return DigitSceneHit(
      nodeId: box.id,
      distance: distance,
      pointX: ray.originX + dx * distance,
      pointY: ray.originY + dy * distance,
      pointZ: ray.originZ + dz * distance,
      normalX: normal[0],
      normalY: normal[1],
      normalZ: normal[2],
    );
  }
}

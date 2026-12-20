import 'dart:math' as math;

import 'package:alhambra_digit_core/digit_core.dart';

import 'geometry.dart';
import 'layout_element.dart';

/// Projected geometry shared by the isometric painter and pointer interaction.
///
/// The footprint is rotated in plan space before projection. [top] is the
/// selectable top face; side faces are intentionally excluded so clicks on
/// visually exposed side walls do not unexpectedly select an object behind
/// the visible top surface.
final class DigitIsometricElementGeometry {
  DigitIsometricElementGeometry._({
    required this.elementId,
    required this.bottom,
    required this.top,
  });

  factory DigitIsometricElementGeometry.fromElement(
    LayoutElement element, {
    required DigitIsometricProjection projection,
    double elevation = 0,
    double previewHeight = 0.6,
  }) {
    if (!elevation.isFinite ||
        !previewHeight.isFinite ||
        previewHeight < 0) {
      throw ArgumentError('Elevation must be finite and preview height non-negative.');
    }

    final x = element.position.x;
    final y = element.position.y;
    final width = element.size.width;
    final depth = element.size.depth;
    final centerX = x + width / 2;
    final centerY = y + depth / 2;
    final radians = element.rotationDeg * math.pi / 180;
    final cosine = math.cos(radians);
    final sine = math.sin(radians);
    final corners = <(double, double)>[
      (x, y),
      (x + width, y),
      (x + width, y + depth),
      (x, y + depth),
    ];

    final bottom = <DigitProjectedPoint>[];
    final top = <DigitProjectedPoint>[];
    for (final corner in corners) {
      final dx = corner.$1 - centerX;
      final dy = corner.$2 - centerY;
      final rotatedX = centerX + dx * cosine - dy * sine;
      final rotatedY = centerY + dx * sine + dy * cosine;
      bottom.add(projection.project(
        x: rotatedX,
        y: rotatedY,
        elevation: elevation,
      ));
      top.add(projection.project(
        x: rotatedX,
        y: rotatedY,
        elevation: elevation + previewHeight,
      ));
    }

    return DigitIsometricElementGeometry._(
      elementId: element.id,
      bottom: List.unmodifiable(bottom),
      top: List.unmodifiable(top),
    );
  }

  final String elementId;
  final List<DigitProjectedPoint> bottom;
  final List<DigitProjectedPoint> top;

  /// Returns whether a point in projection coordinates is inside the top face.
  ///
  /// Boundary points count as hits to make thin projected edges selectable.
  bool containsTopFace(DigitProjectedPoint point, {double tolerance = 1e-9}) {
    if (!point.isFinite || !tolerance.isFinite || tolerance < 0) return false;
    var inside = false;
    for (var i = 0, j = top.length - 1; i < top.length; j = i++) {
      final a = top[j];
      final b = top[i];
      if (_distanceToSegmentSquared(point, a, b) <= tolerance * tolerance) {
        return true;
      }
      final crosses = (a.y > point.y) != (b.y > point.y);
      if (crosses) {
        final intersectionX =
            (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x;
        if (point.x < intersectionX) inside = !inside;
      }
    }
    return inside;
  }

  static double _distanceToSegmentSquared(
    DigitProjectedPoint point,
    DigitProjectedPoint start,
    DigitProjectedPoint end,
  ) {
    final dx = end.x - start.x;
    final dy = end.y - start.y;
    final lengthSquared = dx * dx + dy * dy;
    if (lengthSquared == 0) {
      final px = point.x - start.x;
      final py = point.y - start.y;
      return px * px + py * py;
    }
    final projection = (((point.x - start.x) * dx +
                (point.y - start.y) * dy) /
            lengthSquared)
        .clamp(0.0, 1.0);
    final nearestX = start.x + projection * dx;
    final nearestY = start.y + projection * dy;
    final px = point.x - nearestX;
    final py = point.y - nearestY;
    return px * px + py * py;
  }
}

/// Resolves overlapping isometric top faces using painter order.
///
/// Supply geometries in the exact order they are painted (back-to-front).
/// The last matching item is visually on top and therefore wins.
String? hitTestIsometricElements(
  Iterable<DigitIsometricElementGeometry> geometries,
  DigitProjectedPoint point,
) {
  final ordered = geometries.toList(growable: false);
  for (final geometry in ordered.reversed) {
    if (geometry.containsTopFace(point)) return geometry.elementId;
  }
  return null;
}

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


/// The exact fitted transform shared by isometric painting and pointer input.
///
/// Coordinates passed to [viewportToProjected] are local to the isometric
/// canvas (after the host's pan/zoom transform has been inverted by Flutter).
final class DigitIsometricViewportTransform {
  const DigitIsometricViewportTransform._({
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  factory DigitIsometricViewportTransform.fit({
    required Iterable<DigitProjectedPoint> points,
    required double width,
    required double height,
    double padding = 28,
  }) {
    if (!width.isFinite ||
        !height.isFinite ||
        !padding.isFinite ||
        width <= 0 ||
        height <= 0 ||
        padding < 0) {
      throw ArgumentError('Viewport dimensions must be finite and positive.');
    }
    final values = points.toList(growable: false);
    if (values.isEmpty || values.any((point) => !point.isFinite)) {
      throw ArgumentError('At least one finite projected point is required.');
    }
    final minX = values.map((point) => point.x).reduce((a, b) => a < b ? a : b);
    final maxX = values.map((point) => point.x).reduce((a, b) => a > b ? a : b);
    final minY = values.map((point) => point.y).reduce((a, b) => a < b ? a : b);
    final maxY = values.map((point) => point.y).reduce((a, b) => a > b ? a : b);
    final contentWidth = (maxX - minX).clamp(1.0, double.infinity).toDouble();
    final contentHeight = (maxY - minY).clamp(1.0, double.infinity).toDouble();
    final fitX = (width - padding * 2) / contentWidth;
    final fitY = (height - padding * 2) / contentHeight;
    final scale = (fitX < fitY ? fitX : fitY)
        .clamp(0.01, 100.0)
        .toDouble();
    return DigitIsometricViewportTransform._(
      scale: scale,
      offsetX: (width - contentWidth * scale) / 2 - minX * scale,
      offsetY: (height - contentHeight * scale) / 2 - minY * scale,
    );
  }

  final double scale;
  final double offsetX;
  final double offsetY;

  DigitProjectedPoint viewportToProjected(double x, double y) =>
      DigitProjectedPoint((x - offsetX) / scale, (y - offsetY) / scale);

  ({double x, double y}) projectedToViewport(DigitProjectedPoint point) => (
        x: point.x * scale + offsetX,
        y: point.y * scale + offsetY,
      );
}

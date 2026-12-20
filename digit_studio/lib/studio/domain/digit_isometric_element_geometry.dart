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


/// Applies the isometric marquee modifier policy without mutating either input.
///
/// Toggle takes precedence if both modifier flags are true (for example,
/// when a platform reports overlapping modifier states). Plain selection
/// replaces the current set; additive selection unions it; toggle selection
/// computes the symmetric difference.
Set<String> applyIsometricMarqueeSelection({
  required Iterable<String> currentSelection,
  required Iterable<String> hitIds,
  bool additive = false,
  bool toggle = false,
}) {
  final next = Set<String>.of(currentSelection);
  final hits = hitIds.toSet();
  if (toggle) {
    for (final id in hits) {
      if (!next.remove(id)) next.add(id);
    }
  } else if (additive) {
    next.addAll(hits);
  } else {
    next
      ..clear()
      ..addAll(hits);
  }
  return next;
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


/// Axis-aligned marquee rectangle in fitted isometric viewport coordinates.
final class DigitIsometricViewportRect {
  DigitIsometricViewportRect({
    required double left,
    required double top,
    required double right,
    required double bottom,
  })  : left = math.min(left, right),
        top = math.min(top, bottom),
        right = math.max(left, right),
        bottom = math.max(top, bottom) {
    if (![left, top, right, bottom].every((value) => value.isFinite)) {
      throw ArgumentError('Marquee coordinates must be finite.');
    }
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  List<({double x, double y})> get corners => [
        (x: left, y: top),
        (x: right, y: top),
        (x: right, y: bottom),
        (x: left, y: bottom),
      ];

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;
}

/// Returns IDs whose projected top faces intersect [marquee].
///
/// A partial intersection counts as a hit. This is intentional for marquee
/// selection: a visible portion of an element is sufficient to include it.
Set<String> selectIsometricElementsInViewportRect(
  Iterable<DigitIsometricElementGeometry> geometries, {
  required DigitIsometricViewportTransform transform,
  required DigitIsometricViewportRect marquee,
}) {
  final selected = <String>{};
  for (final geometry in geometries) {
    final polygon = geometry.top
        .map(transform.projectedToViewport)
        .toList(growable: false);
    if (_isPolygonIntersectingViewportRect(
      polygon,
      marquee,
      geometry,
      transform,
    )) {
      selected.add(geometry.elementId);
    }
  }
  return selected;
}

bool _isPolygonIntersectingViewportRect(
  List<({double x, double y})> polygon,
  DigitIsometricViewportRect rect,
  DigitIsometricElementGeometry geometry,
  DigitIsometricViewportTransform transform,
) {
  if (polygon.any((point) => rect.contains(point.x, point.y))) return true;

  for (final corner in rect.corners) {
    final projected = transform.viewportToProjected(corner.x, corner.y);
    if (geometry.containsTopFace(projected)) return true;
  }

  for (var i = 0; i < polygon.length; i++) {
    final start = polygon[i];
    final end = polygon[(i + 1) % polygon.length];
    for (var j = 0; j < 4; j++) {
      final rectStart = rect.corners[j];
      final rectEnd = rect.corners[(j + 1) % 4];
      if (_segmentsIntersect(
        start.x,
        start.y,
        end.x,
        end.y,
        rectStart.x,
        rectStart.y,
        rectEnd.x,
        rectEnd.y,
      )) {
        return true;
      }
    }
  }
  return false;
}

bool _segmentsIntersect(
  double ax,
  double ay,
  double bx,
  double by,
  double cx,
  double cy,
  double dx,
  double dy,
) {
  double orientation(double px, double py, double qx, double qy, double rx, double ry) =>
      (qx - px) * (ry - py) - (qy - py) * (rx - px);

  bool onSegment(double px, double py, double qx, double qy, double rx, double ry) =>
      rx >= math.min(px, qx) - 1e-9 &&
      rx <= math.max(px, qx) + 1e-9 &&
      ry >= math.min(py, qy) - 1e-9 &&
      ry <= math.max(py, qy) + 1e-9;

  final o1 = orientation(ax, ay, bx, by, cx, cy);
  final o2 = orientation(ax, ay, bx, by, dx, dy);
  final o3 = orientation(cx, cy, dx, dy, ax, ay);
  final o4 = orientation(cx, cy, dx, dy, bx, by);

  if (((o1 > 0 && o2 < 0) || (o1 < 0 && o2 > 0)) &&
      ((o3 > 0 && o4 < 0) || (o3 < 0 && o4 > 0))) {
    return true;
  }
  return (o1.abs() <= 1e-9 && onSegment(ax, ay, bx, by, cx, cy)) ||
      (o2.abs() <= 1e-9 && onSegment(ax, ay, bx, by, dx, dy)) ||
      (o3.abs() <= 1e-9 && onSegment(cx, cy, dx, dy, ax, ay)) ||
      (o4.abs() <= 1e-9 && onSegment(cx, cy, dx, dy, bx, by));
}

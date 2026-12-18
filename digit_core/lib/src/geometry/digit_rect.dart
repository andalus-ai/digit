import 'layout_point.dart';
import 'layout_size.dart';

/// An axis-aligned rectangle in logical layout units.
final class LayoutRect {
  const LayoutRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory LayoutRect.fromPositionAndSize(
    LayoutPoint position,
    LayoutSize size,
  ) =>
      LayoutRect(
        left: position.x,
        top: position.y,
        width: size.width,
        height: size.height,
      );

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;

  LayoutPoint get position => LayoutPoint(left, top);
  LayoutSize get size => LayoutSize(width, height);

  bool get isFinite =>
      left.isFinite &&
      top.isFinite &&
      width.isFinite &&
      height.isFinite &&
      right.isFinite &&
      bottom.isFinite;

  bool get isValid => isFinite && width >= 0 && height >= 0;

  /// Returns this rectangle after validating its geometry.
  LayoutRect validated() {
    if (!isValid) {
      throw ArgumentError.value(
        this,
        'rect',
        'Coordinates must be finite and dimensions non-negative.',
      );
    }
    return this;
  }

  bool contains(LayoutPoint point) =>
      point.x >= left &&
      point.x <= right &&
      point.y >= top &&
      point.y <= bottom;

  @override
  bool operator ==(Object other) =>
      other is LayoutRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'LayoutRect(left: $left, top: $top, width: $width, height: $height)';
}

import 'layout_point.dart';
import 'layout_size.dart';

/// An axis-aligned rectangle in logical layout units.
final class DigitRect {
  const DigitRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory DigitRect.fromPositionAndSize(
    DigitPoint position,
    DigitSize size,
  ) =>
      DigitRect(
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

  DigitPoint get position => DigitPoint(left, top);
  DigitSize get size => DigitSize(width, height);

  bool get isFinite =>
      left.isFinite &&
      top.isFinite &&
      width.isFinite &&
      height.isFinite &&
      right.isFinite &&
      bottom.isFinite;

  bool get isValid => isFinite && width >= 0 && height >= 0;

  /// Returns this rectangle after validating its geometry.
  DigitRect validated() {
    if (!isValid) {
      throw ArgumentError.value(
        this,
        'rect',
        'Coordinates must be finite and dimensions non-negative.',
      );
    }
    return this;
  }

  bool contains(DigitPoint point) =>
      point.x >= left &&
      point.x <= right &&
      point.y >= top &&
      point.y <= bottom;

  @override
  bool operator ==(Object other) =>
      other is DigitRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'DigitRect(left: $left, top: $top, width: $width, height: $height)';
}


/// Backward-compatible Layout geometry name for existing consumers.
typedef LayoutRect = DigitRect;

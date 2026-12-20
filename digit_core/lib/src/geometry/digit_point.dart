/// A two-dimensional point in logical layout units.
final class DigitPoint {
  const DigitPoint(this.x, this.y);

  final double x;
  final double y;

  bool get isFinite => x.isFinite && y.isFinite;

  /// Returns this point after validating its coordinates.
  DigitPoint validated() {
    if (!isFinite) {
      throw ArgumentError.value(this, 'point', 'Coordinates must be finite.');
    }
    return this;
  }

  DigitPoint translate(double dx, double dy) =>
      DigitPoint(x + dx, y + dy);

  @override
  bool operator ==(Object other) =>
      other is DigitPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'DigitPoint($x, $y)';
}


/// Backward-compatible Layout geometry name for existing consumers.
typedef LayoutPoint = DigitPoint;

/// A two-dimensional point in logical layout units.
final class DigitPoint {
  const DigitPoint(this.x, this.y);

  final double x;
  final double y;

  bool get isFinite => x.isFinite && y.isFinite;

  /// Returns this point after validating its coordinates.
  LayoutPoint validated() {
    if (!isFinite) {
      throw ArgumentError.value(this, 'point', 'Coordinates must be finite.');
    }
    return this;
  }

  LayoutPoint translate(double dx, double dy) =>
      LayoutPoint(x + dx, y + dy);

  @override
  bool operator ==(Object other) =>
      other is LayoutPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'LayoutPoint($x, $y)';
}
/// Backward-compatible name retained for existing consumers.
typedef LayoutPoint = DigitPoint;

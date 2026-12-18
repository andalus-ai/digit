/// Persisted, domain-neutral presentation transform for a layout node.
///
/// Position and size remain in [LayoutNode.geometry]. This value stores the
/// rotation and normalized pivot needed to interpret that geometry as a
/// transformed rectangle. Rotation is stored in finite degrees; consumers may
/// normalize it for display without losing the authored value.
final class DigitTransform {
  const DigitTransform({
    this.rotationDegrees = 0,
    this.pivotX = 0.5,
    this.pivotY = 0.5,
  });

  final double rotationDegrees;
  final double pivotX;
  final double pivotY;

  DigitTransform validated() {
    if (!rotationDegrees.isFinite) {
      throw ArgumentError.value(rotationDegrees, 'rotationDegrees');
    }
    if (!pivotX.isFinite || pivotX < 0 || pivotX > 1) {
      throw ArgumentError.value(pivotX, 'pivotX');
    }
    if (!pivotY.isFinite || pivotY < 0 || pivotY > 1) {
      throw ArgumentError.value(pivotY, 'pivotY');
    }
    return this;
  }

  DigitTransform copyWith({
    double? rotationDegrees,
    double? pivotX,
    double? pivotY,
  }) => DigitTransform(
    rotationDegrees: rotationDegrees ?? this.rotationDegrees,
    pivotX: pivotX ?? this.pivotX,
    pivotY: pivotY ?? this.pivotY,
  );

  @override
  bool operator ==(Object other) =>
      other is DigitTransform &&
      other.rotationDegrees == rotationDegrees &&
      other.pivotX == pivotX &&
      other.pivotY == pivotY;

  @override
  int get hashCode => Object.hash(rotationDegrees, pivotX, pivotY);
}

/// Backward-compatible transform name retained for existing Layout consumers.
typedef LayoutTransform = DigitTransform;

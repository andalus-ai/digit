/// A width and height measured in logical layout units.
final class DigitSize {
  const DigitSize(this.width, this.height);

  final double width;
  final double height;

  bool get isFinite => width.isFinite && height.isFinite;
  bool get isNonNegative => width >= 0 && height >= 0;
  bool get isValid => isFinite && isNonNegative;

  /// Returns this size after validating finite, non-negative dimensions.
  DigitSize validated() {
    if (!isValid) {
      throw ArgumentError.value(
        this,
        'size',
        'Dimensions must be finite and non-negative.',
      );
    }
    return this;
  }

  @override
  bool operator ==(Object other) =>
      other is DigitSize &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'DigitSize($width, $height)';
}


/// Backward-compatible Layout geometry name for existing consumers.
typedef LayoutSize = DigitSize;

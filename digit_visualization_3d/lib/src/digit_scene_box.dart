/// Renderer-neutral box input for the optional Digit 3D visualization layer.
///
/// Coordinates use Digit's right-handed world convention: X east, Y north,
/// Z up. Dimensions use the same declared unit as the source document. This
/// is a visualization DTO, not a persisted document entity.
final class DigitSceneBox {
  const DigitSceneBox({
    required this.id,
    required this.label,
    required this.centerX,
    required this.centerY,
    required this.elevation,
    required this.width,
    required this.depth,
    required this.height,
    this.color = 0xff607d8b,
    this.rotationDeg = 0,
    this.levelId,
  });

  final String id;
  final String label;
  final double centerX;
  final double centerY;
  final double elevation;
  final double width;
  final double depth;
  final double height;
  final int color;

  /// Rotation about Digit's world +Z axis, in degrees.
  final double rotationDeg;

  /// Optional stable level ID; null means the object is not level-scoped.
  final String? levelId;

  DigitSceneBox validated() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Scene node ID cannot be blank.');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(
        label,
        'label',
        'Scene node label cannot be blank.',
      );
    }
    if (levelId != null && levelId!.trim().isEmpty) {
      throw ArgumentError.value(
        levelId,
        'levelId',
        'Level ID cannot be blank.',
      );
    }
    final values = [
      centerX,
      centerY,
      elevation,
      width,
      depth,
      height,
      rotationDeg,
    ];
    if (values.any((value) => !value.isFinite)) {
      throw ArgumentError(
        'Scene box coordinates and dimensions must be finite.',
      );
    }
    if (width <= 0 || depth <= 0 || height <= 0) {
      throw ArgumentError('Scene box dimensions must be greater than zero.');
    }
    if (color < 0 || color > 0xffffffff) {
      throw ArgumentError.value(
        color,
        'color',
        'Color must be an unsigned 32-bit ARGB value.',
      );
    }
    return this;
  }
}

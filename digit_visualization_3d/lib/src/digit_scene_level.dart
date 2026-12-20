/// Renderer-neutral description of one storey/floor in a Digit scene.
///
/// Elevation is the absolute world-space Z coordinate of the finished floor
/// surface, not a display-order index. Floor geometry is visualization-only;
/// the host remains responsible for mapping canonical level identity and
/// elevation from its spatial document.
final class DigitSceneLevel {
  const DigitSceneLevel({
    required this.id,
    required this.label,
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.depth,
    required this.elevation,
    this.floorThickness = 0.08,
    this.floorColor = 0xff394653,
  });

  final String id;
  final String label;
  final double centerX;
  final double centerY;
  final double width;
  final double depth;

  /// Absolute world-space Z elevation of the finished floor surface.
  final double elevation;

  /// Visual slab thickness extending below [elevation].
  final double floorThickness;
  final int floorColor;

  DigitSceneLevel validated() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Scene level ID cannot be blank.');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(
        label,
        'label',
        'Scene level label cannot be blank.',
      );
    }
    final values = [centerX, centerY, width, depth, elevation, floorThickness];
    if (values.any((value) => !value.isFinite)) {
      throw ArgumentError(
        'Level coordinates and dimensions must be finite.',
      );
    }
    if (width <= 0 || depth <= 0 || floorThickness <= 0) {
      throw ArgumentError(
        'Level extents and floor thickness must be positive.',
      );
    }
    if (floorColor < 0 || floorColor > 0xffffffff) {
      throw ArgumentError.value(
        floorColor,
        'floorColor',
        'Color must be an unsigned 32-bit ARGB value.',
      );
    }
    return this;
  }
}

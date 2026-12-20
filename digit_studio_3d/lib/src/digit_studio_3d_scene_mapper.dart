import 'package:digit_studio/digit_studio.dart';
import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';

/// Immutable visualization inputs derived from the current Studio schema.
final class DigitStudio3DScene {
  const DigitStudio3DScene({
    required this.boxes,
    required this.levels,
  });

  final List<DigitSceneBox> boxes;
  final List<DigitSceneLevel> levels;
}

/// Maps the existing Studio layout into the optional 3D visualization DTOs.
///
/// Studio currently stores plan footprints, not authoritative object heights
/// or a canonical level model. The mapper therefore uses one explicit ground
/// level and a deliberately illustrative preview extrusion. It never writes
/// those values back to Studio or changes its JSON schema.
abstract final class DigitStudio3DSceneMapper {
  static const double previewExtrusion = 0.6;

  static DigitStudio3DScene fromLayout(LayoutSchema schema) {
    final levelId = 'studio-ground-${schema.id}';
    final level = DigitSceneLevel(
      id: levelId,
      label: '${schema.name} — Ground',
      centerX: schema.canvasSize.width / 2,
      centerY: schema.canvasSize.depth / 2,
      width: schema.canvasSize.width,
      depth: schema.canvasSize.depth,
      elevation: 0,
    );

    final boxes = schema.elements.map((element) {
      return DigitSceneBox(
        id: element.id,
        label: element.label.isEmpty ? element.typeId : element.label,
        centerX: element.position.x,
        centerY: element.position.y,
        elevation: 0,
        width: element.size.width,
        depth: element.size.depth,
        height: previewExtrusion,
        // Studio's plan canvas is Y-down and its positive angle is clockwise.
        // The Digit 3D world is Y-north/Z-up, so invert at this boundary.
        rotationDeg: -element.rotationDeg,
        levelId: levelId,
      );
    }).toList(growable: false);

    return DigitStudio3DScene(
      boxes: List.unmodifiable(boxes),
      levels: List.unmodifiable([level]),
    );
  }
}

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
/// Studio stores top-left-origin, Y-down plan footprints. Digit 3D uses a
/// center-based X-east/Y-north/Z-up world. This adapter performs that
/// conversion without changing the persisted Studio coordinates.
abstract final class DigitStudio3DSceneMapper {
  static const double previewExtrusion = 0.6;

  static DigitStudio3DScene fromLayout(LayoutSchema schema) {
    final levelId = 'studio-ground-${schema.id}';
    final level = DigitSceneLevel(
      id: levelId,
      label: '${schema.name} — Ground',
      centerX: schema.canvasSize.width / 2,
      centerY: -schema.canvasSize.depth / 2,
      width: schema.canvasSize.width,
      depth: schema.canvasSize.depth,
      elevation: 0,
    );

    final boxes = schema.elements.map((element) {
      return DigitSceneBox(
        id: element.id,
        label: element.label.isEmpty ? element.typeId : element.label,
        centerX: element.position.x + element.size.width / 2,
        centerY: -(element.position.y + element.size.depth / 2),
        elevation: 0,
        width: element.size.width,
        depth: element.size.depth,
        height: previewExtrusion,
        // Studio's plan canvas is Y-down and its positive angle is clockwise.
        // Digit's Y-north frame therefore requires the opposite yaw sign.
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

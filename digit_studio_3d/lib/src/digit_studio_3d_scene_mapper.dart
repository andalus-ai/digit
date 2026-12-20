import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';
import 'package:digit_studio/digit_studio.dart';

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

  static DigitStudio3DScene fromLayout(
    LayoutSchema schema, {
    List<DigitLevelDescriptor> levels = const [],
    String? Function(String elementId)? levelIdForElement,
  }) {
    final effectiveLevels = levels.isEmpty
        ? [
            DigitLevelDescriptor(
              id: 'studio-ground-${schema.id}',
              label: '${schema.name} — Ground',
              planBounds: DigitRect(
                left: 0,
                top: 0,
                width: schema.canvasSize.width,
                height: schema.canvasSize.depth,
              ),
              elevation: 0,
            ),
          ]
        : levels;
    final levelIds = effectiveLevels.map((level) => level.id).toSet();
    if (levelIds.length != effectiveLevels.length) {
      throw ArgumentError('Level IDs must be unique.');
    }
    for (final level in effectiveLevels) {
      level.validated();
    }

    final levelDtos = effectiveLevels
        .map(
          (level) => DigitSceneLevel(
            id: level.id,
            label: level.label,
            centerX: level.planBounds.left + level.planBounds.width / 2,
            centerY: -(level.planBounds.top + level.planBounds.height / 2),
            width: level.planBounds.width,
            depth: level.planBounds.height,
            elevation: level.elevation,
          ),
        )
        .toList(growable: false);
    final fallbackLevelId = levels.isEmpty ? effectiveLevels.single.id : null;

    final boxes = schema.elements
        .map((element) {
          final resolvedLevelId =
              levelIdForElement?.call(element.id) ?? fallbackLevelId;
          if (resolvedLevelId != null && !levelIds.contains(resolvedLevelId)) {
            throw ArgumentError(
              'Element ${element.id} references unknown level "$resolvedLevelId".',
            );
          }
          final resolvedLevel = resolvedLevelId == null
              ? null
              : effectiveLevels.firstWhere(
                  (level) => level.id == resolvedLevelId,
                );
          return DigitSceneBox(
            id: element.id,
            label: element.label.isEmpty ? element.typeId : element.label,
            centerX: element.position.x + element.size.width / 2,
            centerY: -(element.position.y + element.size.depth / 2),
            elevation: resolvedLevel?.elevation ?? 0,
            width: element.size.width,
            depth: element.size.depth,
            height: previewExtrusion,
            // Studio's plan canvas is Y-down and its positive angle is clockwise.
            // Digit's Y-north frame therefore requires the opposite yaw sign.
            rotationDeg: -element.rotationDeg,
            levelId: resolvedLevelId,
          );
        })
        .toList(growable: false);

    return DigitStudio3DScene(
      boxes: List.unmodifiable(boxes),
      levels: List.unmodifiable(levelDtos),
    );
  }
}

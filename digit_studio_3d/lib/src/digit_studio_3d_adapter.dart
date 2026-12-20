import 'package:flutter/material.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';

import 'digit_studio_3d_scene_mapper.dart';

/// Optional builder to pass directly to [StudioScreen.scene3DBuilder].
///
/// Example:
/// ```dart
/// StudioScreen(scene3DBuilder: buildDigitStudio3DView)
/// ```
Widget buildDigitStudio3DView(
  BuildContext context,
  LayoutSchema schema,
  Set<String> selectedIds,
  ValueChanged<String> onNodeSelected,
) {
  final scene = DigitStudio3DSceneMapper.fromLayout(schema);
  return DigitScene3DView(
    boxes: scene.boxes,
    levels: scene.levels,
    selectedNodeIds: selectedIds,
    onNodeSelected: onNodeSelected,
  );
}

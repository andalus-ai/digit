import 'package:flutter/material.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';

import 'digit_studio_3d_scene_mapper.dart';

/// Backward-compatible single-level builder for existing Studio hosts.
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

/// Level-aware builder to pass as [StudioScreen.multiLevelScene3DBuilder].
Widget buildDigitStudioMultiLevel3DView(
  BuildContext context,
  LayoutSchema schema,
  Set<String> selectedIds,
  ValueChanged<String> onNodeSelected,
  List<DigitLevelDescriptor> levels,
  Set<String>? visibleLevelIds,
  StudioElementLevelResolver? levelIdForElement,
) {
  final scene = DigitStudio3DSceneMapper.fromLayout(
    schema,
    levels: levels,
    levelIdForElement: levelIdForElement,
  );
  return DigitScene3DView(
    boxes: scene.boxes,
    levels: scene.levels,
    visibleLevelIds: visibleLevelIds,
    selectedNodeIds: selectedIds,
    onNodeSelected: onNodeSelected,
  );
}

/// Level-aware builder to pass as [StudioScreen.multiLevelScene3DBuilder].
Widget buildDigitStudioMultiLevel3DView(
  BuildContext context,
  LayoutSchema schema,
  Set<String> selectedIds,
  ValueChanged<String> onNodeSelected,
  List<DigitLevelDescriptor> levels,
  Set<String>? visibleLevelIds,
  StudioElementLevelResolver? levelIdForElement,
) {
  final scene = DigitStudio3DSceneMapper.fromLayout(
    schema,
    levels: levels,
    levelIdForElement: levelIdForElement,
  );
  return DigitScene3DView(
    boxes: scene.boxes,
    levels: scene.levels,
    visibleLevelIds: visibleLevelIds,
    selectedNodeIds: selectedIds,
    onNodeSelected: onNodeSelected,
  );
}

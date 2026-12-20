import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:alhambra_digit_core/digit_core.dart';

import '../application/studio_controller.dart';
import '../application/studio_state.dart';
import '../application/studio_view_builders.dart';
import 'widgets/element_palette.dart';
import 'widgets/inspector_panel.dart';
import 'widgets/keyboard_shortcuts.dart';
import 'widgets/digit_canvas.dart';
import 'widgets/operation_panel.dart';
import 'widgets/studio_toolbar.dart';

/// Top-level Digital Twin Studio screen.
///
/// - Workbench (design mode): palette · canvas · inspector — click-and-drag
///   authoring, multi-select, keyboard shortcuts, auto-generate, JSON
///   import/export, and Save/Open against `LayoutRepository`.
/// - Operation Viewer (operate mode): canvas · operations panel — a
///   read-only status view with a legend, utilization stats and an
///   optional simulated live feed.
class StudioScreen extends ConsumerWidget {
  const StudioScreen({
    super.key,
    this.scene3DBuilder,
    this.multiLevelScene3DBuilder,
    this.levels = const [],
    this.levelIdForElement,
  });

  /// Optional host-supplied 3D renderer. When absent, Studio stays 2D/isometric
  /// only and does not pull a 3D package into its dependency graph.
  final Studio3DViewBuilder? scene3DBuilder;

  /// Level-aware optional renderer. Takes precedence over [scene3DBuilder].
  final StudioMultiLevel3DViewBuilder? multiLevelScene3DBuilder;

  /// Optional host-owned levels. Studio does not persist or infer membership.
  final List<DigitLevelDescriptor> levels;

  /// Resolves each stable element ID to a host-owned level ID.
  final StudioElementLevelResolver? levelIdForElement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canvasKey = GlobalKey<LayoutCanvasState>();
    final mode = ref.watch(studioControllerProvider.select((s) => s.mode));
    for (final level in levels) {
      level.validated();
    }

    return Scaffold(
      appBar: StudioToolbar(
        canvasKey: canvasKey,
        supports3D: scene3DBuilder != null || multiLevelScene3DBuilder != null,
        levels: levels,
      ),
      body: StudioKeyboardShortcuts(
        child: Row(
          children: [
            if (mode == StudioMode.design) const ElementPalette(),
            Expanded(
              child: LayoutCanvas(
                key: canvasKey,
                scene3DBuilder: scene3DBuilder,
                multiLevelScene3DBuilder: multiLevelScene3DBuilder,
                levels: levels,
                levelIdForElement: levelIdForElement,
              ),
            ),
            if (mode == StudioMode.design) const InspectorPanel(),
            if (mode == StudioMode.operate) const OperationPanel(),
          ],
        ),
      ),
    );
  }
}

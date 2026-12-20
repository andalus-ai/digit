import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  const StudioScreen({super.key, this.scene3DBuilder});

  /// Optional host-supplied 3D renderer. When absent, Studio stays 2D/isometric
  /// only and does not pull a 3D package into its dependency graph.
  final Studio3DViewBuilder? scene3DBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canvasKey = GlobalKey<LayoutCanvasState>();
    final mode = ref.watch(studioControllerProvider.select((s) => s.mode));

    return Scaffold(
      appBar: StudioToolbar(
        canvasKey: canvasKey,
        supports3D: scene3DBuilder != null,
      ),
      body: StudioKeyboardShortcuts(
        child: Row(
          children: [
            if (mode == StudioMode.design) const ElementPalette(),
            Expanded(
              child: LayoutCanvas(
                key: canvasKey,
                scene3DBuilder: scene3DBuilder,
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

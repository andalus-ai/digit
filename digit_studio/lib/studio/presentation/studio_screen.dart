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
class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({
    super.key,
    this.scene3DBuilder,
    this.multiLevelScene3DBuilder,
    this.levels = const [],
    this.levelIdForElement,
    this.activeLevelId,
    this.onElementCreatedInLevel,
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

  /// Explicit destination level for new palette drops. Null leaves placement
  /// unassigned; Studio never infers a level from descriptor order.
  final String? activeLevelId;

  /// Host callback that records the new stable ID in its own level mapping.
  final StudioElementCreatedInLevel? onElementCreatedInLevel;

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  final GlobalKey<LayoutCanvasState> _canvasKey =
      GlobalKey<LayoutCanvasState>();

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(studioControllerProvider.select((s) => s.mode));
    for (final level in widget.levels) {
      level.validated();
    }
    if (widget.activeLevelId != null &&
        !widget.levels.any((level) => level.id == widget.activeLevelId)) {
      throw ArgumentError.value(
        widget.activeLevelId,
        'activeLevelId',
        'Must identify one of the supplied host-owned levels.',
      );
    }

    return Scaffold(
      appBar: StudioToolbar(
        canvasKey: _canvasKey,
        supports3D: widget.scene3DBuilder != null || widget.multiLevelScene3DBuilder != null,
        levels: widget.levels,
      ),
      body: StudioKeyboardShortcuts(
        child: Row(
          children: [
            if (mode == StudioMode.design) const ElementPalette(),
            Expanded(
              child: LayoutCanvas(
                key: _canvasKey,
                scene3DBuilder: widget.scene3DBuilder,
                multiLevelScene3DBuilder: widget.multiLevelScene3DBuilder,
                levels: widget.levels,
                levelIdForElement: widget.levelIdForElement,
                activeLevelId: widget.activeLevelId,
                onElementCreatedInLevel: widget.onElementCreatedInLevel,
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:alhambra_digit_core/digit_core.dart';

import '../../application/studio_controller.dart';
import '../../application/studio_state.dart';
import '../../domain/domain_preset.dart';
import 'auto_generate_dialog.dart';
import 'digit_canvas.dart';
import 'save_load_dialogs.dart';
import 'schema_dialogs.dart';

class StudioToolbar extends ConsumerStatefulWidget implements PreferredSizeWidget {
  final GlobalKey<LayoutCanvasState> canvasKey;
  final bool supports3D;
  final List<DigitLevelDescriptor> levels;

  const StudioToolbar({
    super.key,
    required this.canvasKey,
    this.supports3D = false,
    this.levels = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  ConsumerState<StudioToolbar> createState() => StudioToolbarState();
}

class StudioToolbarState extends ConsumerState<StudioToolbar> {
  DigitViewMode _viewMode = DigitViewMode.plan2D;

  @override
  Widget build(BuildContext context) {
    final canvasKey = widget.canvasKey;
    final ref = this.ref;
    final state = ref.watch(studioControllerProvider);
    final controller = ref.read(studioControllerProvider.notifier);
    final isDesign = state.mode == StudioMode.design;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactToolbar = screenWidth < 900;
    final actionsWidth = (screenWidth * 0.55).clamp(180.0, 440.0);

    return AppBar(
      title: Row(
        children: [
          Text(compactToolbar ? 'Digit' : 'Digital Twin Studio'),
          const SizedBox(width: 16),
          if (!compactToolbar)
            DropdownButton<String>(
              value: state.schema.domainType,
              underline: const SizedBox.shrink(),
              items: [
                for (final preset in DomainPresets.all)
                  DropdownMenuItem(value: preset.id, child: Text(preset.label)),
              ],
              onChanged: (domainId) async {
                if (domainId == null || domainId == state.schema.domainType) return;
                if (state.schema.elements.isNotEmpty) {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Switch domain?'),
                      content: const Text(
                        'This clears the current layout. Save or export it first if you want to keep it.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Switch'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                }
                controller.switchDomain(domainId);
              },
            ),
        ],
      ),
      actions: [
        SizedBox(
          width: actionsWidth,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
        SegmentedButton<DigitViewMode>(
          segments: [
            ButtonSegment(
              value: DigitViewMode.plan2D,
              label: Text('2D'),
              icon: Icon(Icons.grid_on_outlined),
            ),
            ButtonSegment(
              value: DigitViewMode.isometric,
              label: Text('Isometric'),
              icon: Icon(Icons.view_in_ar_outlined),
            ),
            ButtonSegment(
              value: DigitViewMode.scene3D,
              label: Text('3D'),
              icon: Icon(Icons.view_in_ar),
              enabled: widget.supports3D,
            ),
          ],
          selected: {_viewMode},
          onSelectionChanged: (selection) {
            if (selection.isEmpty ||
                (selection.first == DigitViewMode.scene3D && !widget.supports3D)) {
              return;
            }
            setState(() => _viewMode = selection.first);
            canvasKey.currentState?.setViewMode(selection.first);
          },
        ),
        if (widget.levels.isNotEmpty) ...[
          PopupMenuButton<String>(
            tooltip: 'Visible levels',
            icon: const Icon(Icons.layers_outlined),
            onSelected: (levelId) {
              final current = state.visibleLevelIds == null
                  ? widget.levels.map((level) => level.id).toSet()
                  : Set<String>.of(state.visibleLevelIds!);
              if (!current.remove(levelId)) current.add(levelId);
              controller.setVisibleLevelIds(
                current.length == widget.levels.length ? null : current,
              );
            },
            itemBuilder: (context) => [
              for (final level in widget.levels)
                CheckedPopupMenuItem<String>(
                  value: level.id,
                  checked: state.visibleLevelIds == null ||
                      state.visibleLevelIds!.contains(level.id),
                  child: Text(level.label),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
        SegmentedButton<StudioMode>(
          segments: const [
            ButtonSegment(value: StudioMode.design, label: Text('Workbench'), icon: Icon(Icons.edit_outlined)),
            ButtonSegment(value: StudioMode.operate, label: Text('Operation Viewer'), icon: Icon(Icons.monitor_heart_outlined)),
          ],
          selected: {state.mode},
          onSelectionChanged: (selection) => controller.setMode(selection.first),
        ),
        const SizedBox(width: 12),
        if (isDesign) ...[
          IconButton(tooltip: 'Undo (Ctrl+Z)', icon: const Icon(Icons.undo), onPressed: state.canUndo ? controller.undo : null),
          IconButton(tooltip: 'Redo (Ctrl+Shift+Z)', icon: const Icon(Icons.redo), onPressed: state.canRedo ? controller.redo : null),
          IconButton(
            tooltip: state.snapToGrid ? 'Snap to grid: on' : 'Snap to grid: off',
            icon: Icon(state.snapToGrid ? Icons.grid_on : Icons.grid_off),
            onPressed: controller.toggleSnap,
          ),
          IconButton(
            tooltip: 'Select all (Ctrl+A)',
            icon: const Icon(Icons.select_all_outlined),
            onPressed: state.schema.elements.isEmpty ? null : controller.selectAll,
          ),
          IconButton(
            tooltip: 'Duplicate selection (Ctrl+D)',
            icon: const Icon(Icons.copy_outlined),
            onPressed: state.hasSelection ? controller.duplicateSelected : null,
          ),
          IconButton(
            tooltip: 'Delete selection (Del)',
            icon: const Icon(Icons.delete_outline),
            onPressed: state.hasSelection ? controller.removeSelected : null,
          ),
          IconButton(
            tooltip: 'Auto-generate layout',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: controller.hasGeneratorForCurrentDomain
                ? () => showDialog(context: context, builder: (_) => const AutoGenerateDialog())
                : null,
          ),
          IconButton(tooltip: 'Clear layout', icon: const Icon(Icons.layers_clear_outlined), onPressed: controller.clearLayout),
          const VerticalDivider(width: 24, indent: 12, endIndent: 12),
          IconButton(
            tooltip: 'Save layout',
            icon: const Icon(Icons.save_outlined),
            onPressed: () => showSaveLayoutDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Open saved layout',
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: () => showOpenLayoutDialog(context),
          ),
          const VerticalDivider(width: 24, indent: 12, endIndent: 12),
        ],
        IconButton(tooltip: 'Zoom in', icon: const Icon(Icons.zoom_in), onPressed: _viewMode == DigitViewMode.scene3D
              ? null
              : () => canvasKey.currentState?.zoomIn()),
        IconButton(tooltip: 'Zoom out', icon: const Icon(Icons.zoom_out), onPressed: _viewMode == DigitViewMode.scene3D
              ? null
              : () => canvasKey.currentState?.zoomOut()),
        IconButton(
          tooltip: 'Reset view',
          icon: const Icon(Icons.center_focus_strong_outlined),
          onPressed: _viewMode == DigitViewMode.scene3D
              ? null
              : () => canvasKey.currentState?.resetView(),
        ),
        IconButton(
          tooltip: 'Export schema (JSON)',
          icon: const Icon(Icons.file_upload_outlined),
          onPressed: () => showExportSchemaDialog(context, controller.exportJson()),
        ),
        if (isDesign)
          IconButton(
            tooltip: 'Import schema (JSON)',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => showImportSchemaDialog(context, controller),
          ),
        const SizedBox(width: 8),
            ],
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/numeric_field.dart';
import '../../../widgets/section_label.dart';
import '../../../widgets/side_panel.dart';
import '../../../widgets/status_dot.dart';
import '../../application/studio_controller.dart';
import '../../application/studio_state.dart';
import '../../domain/domain_preset.dart';
import '../../domain/element_status.dart';
import '../../domain/geometry.dart';
import '../theme/element_visuals.dart';

/// Shows and (unless [readOnly]) edits the selected element(s):
/// - exactly one selected → full detail editor (label/position/size/
///   rotation/status/lock/properties + duplicate/front/back/delete).
/// - more than one selected → a compact bulk-action view (status/lock/
///   duplicate/delete apply to the whole selection).
/// - none selected → an empty-state placeholder.
class InspectorPanel extends ConsumerWidget {
  final bool readOnly;

  const InspectorPanel({super.key, this.readOnly = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(studioControllerProvider);
    final controller = ref.read(studioControllerProvider.notifier);

    if (state.selectionCount == 0) {
      return const SidePanel(
        width: 280,
        children: [
          SizedBox(height: 32),
          Center(child: Text('Select an element to inspect its details.', textAlign: TextAlign.center)),
        ],
      );
    }

    if (state.selectionCount > 1) {
      return _BulkInspector(state: state, controller: controller, readOnly: readOnly);
    }

    final element = state.selectedElement!;
    final preset = DomainPresets.byId(state.schema.domainType);
    final typeDef = preset.typeById(element.typeId);
    final editable = !readOnly && !element.locked;

    return SidePanel(
      width: 280,
      children: [
        Row(
          children: [
            Expanded(child: Text(typeDef?.label ?? element.typeId, style: Theme.of(context).textTheme.titleSmall)),
            if (element.locked) const Icon(Icons.lock_outline, size: 16),
          ],
        ),
        Text(element.id, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        SectionLabel('Label'),
        TextFormField(
          key: ValueKey('label-${element.id}'),
          initialValue: element.label,
          readOnly: !editable,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
          onFieldSubmitted: (value) => controller.renameElement(element.id, value),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: NumericField(
                label: 'X (m)',
                value: element.position.x,
                enabled: editable,
                onChanged: (x) => controller.setElementPosition(element.id, Point2D(x, element.position.y)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NumericField(
                label: 'Y (m)',
                value: element.position.y,
                enabled: editable,
                onChanged: (y) => controller.setElementPosition(element.id, Point2D(element.position.x, y)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: NumericField(
                label: 'Width (m)',
                value: element.size.width,
                min: 0.1,
                enabled: editable,
                onChanged: (w) => controller.resizeElement(element.id, Size2D(w, element.size.depth)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NumericField(
                label: 'Depth (m)',
                value: element.size.depth,
                min: 0.1,
                enabled: editable,
                onChanged: (d) => controller.resizeElement(element.id, Size2D(element.size.width, d)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        NumericField(
          label: 'Rotation (°)',
          value: element.rotationDeg,
          min: 0,
          max: 360,
          step: 15,
          decimals: 0,
          enabled: editable,
          onChanged: (deg) => controller.rotateElement(element.id, deg - element.rotationDeg),
        ),
        const SizedBox(height: 12),
        SectionLabel('Status'),
        DropdownButtonFormField<ElementStatus>(
          isExpanded: true,
          value: element.status,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
          items: [
            for (final status in ElementStatus.values)
              DropdownMenuItem(
                value: status,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusDot(color: ElementVisuals.statusColor(status)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ElementVisuals.statusLabel(status),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: readOnly ? null : (status) => status == null ? null : controller.setElementStatus(element.id, status),
        ),
        if (element.properties.isNotEmpty) ...[
          SectionLabel('Properties'),
          for (final entry in element.properties.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('${entry.key}: ${entry.value}', style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
        if (element.parentId != null) ...[
          const SizedBox(height: 8),
          Text('Part of: ${element.parentId}', style: Theme.of(context).textTheme.bodySmall),
        ],
        if (!readOnly) ...[
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: controller.duplicateSelected,
                icon: const Icon(Icons.copy_outlined, size: 16),
                label: const Text('Duplicate'),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.setLocked(element.id, !element.locked),
                icon: Icon(element.locked ? Icons.lock_open_outlined : Icons.lock_outline, size: 16),
                label: Text(element.locked ? 'Unlock' : 'Lock'),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.bringToFront(element.id),
                icon: const Icon(Icons.flip_to_front_outlined, size: 16),
                label: const Text('Front'),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.sendToBack(element.id),
                icon: const Icon(Icons.flip_to_back_outlined, size: 16),
                label: const Text('Back'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await confirmDialog(
                  context,
                  title: 'Delete "${element.label.isEmpty ? element.typeId : element.label}"?',
                  destructive: true,
                );
                if (confirmed) controller.removeElement(element.id);
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
              style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ],
    );
  }
}

class _BulkInspector extends StatelessWidget {
  final StudioState state;
  final StudioController controller;
  final bool readOnly;

  const _BulkInspector({required this.state, required this.controller, required this.readOnly});

  @override
  Widget build(BuildContext context) {
    final elements = state.selectedElements;
    final allLocked = elements.every((e) => e.locked);

    return SidePanel(
      width: 280,
      children: [
        Text('${elements.length} elements selected', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 16),
        if (!readOnly) ...[
          SectionLabel('Set status for all'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final status in ElementStatus.values)
                ActionChip(
                  avatar: StatusDot(color: ElementVisuals.statusColor(status)),
                  label: Text(ElementVisuals.statusLabel(status)),
                  onPressed: () => controller.setSelectedStatus(status),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: controller.duplicateSelected,
                icon: const Icon(Icons.copy_outlined, size: 16),
                label: const Text('Duplicate'),
              ),
              OutlinedButton.icon(
                onPressed: controller.toggleLockSelected,
                icon: Icon(allLocked ? Icons.lock_open_outlined : Icons.lock_outline, size: 16),
                label: Text(allLocked ? 'Unlock all' : 'Lock all'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await confirmDialog(context, title: 'Delete ${elements.length} elements?', destructive: true);
                if (confirmed) controller.removeSelected();
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete all'),
              style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ],
    );
  }
}

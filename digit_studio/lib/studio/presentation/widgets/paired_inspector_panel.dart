import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/material.dart';

import '../../../widgets/numeric_field.dart';
import '../../application/digit_studio_host_controller.dart';
import '../../application/studio_state.dart';

/// Design-time inspector for the paired Studio host.
///
/// It intentionally edits only fields represented by the canonical Core
/// document. Operational status and opaque Studio sidecar properties are not
/// written through this panel.
class DigitStudioPairedInspectorPanel extends StatelessWidget {
  const DigitStudioPairedInspectorPanel({required this.host, super.key});

  final DigitStudioHostController host;

  @override
  Widget build(BuildContext context) {
    final state = host.state;
    final selected = host.document.nodes
        .where((node) => state.selectedNodeIds.contains(node.id))
        .toList(growable: false);

    if (selected.isEmpty) {
      return const _InspectorEmptyState();
    }
    if (selected.length > 1) {
      final canDuplicate = selected.every((node) => !node.isLocked);
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Semantics(
            header: true,
            child: Text(
              '${selected.length} elements selected',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
            ),
            onPressed: canDuplicate && state.mode == StudioMode.design
                ? () => host.duplicateNodes(state.selectedNodeIds)
                : null,
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Duplicate selection'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
            ),
            onPressed: state.mode == StudioMode.design
                ? () => host.removeNodesCascade(state.selectedNodeIds)
                : null,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete selection'),
          ),
        ],
      );
    }

    final node = selected.single;
    final editable = state.mode == StudioMode.design && !node.isLocked;
    final geometry = node.geometry;
    final rotation = node.transform.rotationDegrees;

    return ListView(
      key: const ValueKey('paired-inspector-panel'),
      padding: const EdgeInsets.all(16),
      children: [
        Semantics(
          header: true,
          child: Text(
            node.name?.isNotEmpty == true ? node.name! : node.kind,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: 'Element ID',
          child: SelectableText(
            node.id,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: ValueKey('paired-node-label-${node.id}'),
          initialValue: node.name ?? '',
          readOnly: !editable,
          decoration: const InputDecoration(
            labelText: 'Label',
            border: OutlineInputBorder(),
            constraints: BoxConstraints(minHeight: 52),
          ),
          onFieldSubmitted: (value) {
            if (value.trim().isNotEmpty) host.renameNode(node.id, value);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: NumericField(
                label: 'X (m)',
                value: geometry.left,
                enabled: editable,
                onChanged: (value) => host.setNodeGeometry(
                  node.id,
                  LayoutRect(
                    left: value,
                    top: geometry.top,
                    width: geometry.width,
                    height: geometry.height,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NumericField(
                label: 'Y (m)',
                value: geometry.top,
                enabled: editable,
                onChanged: (value) => host.setNodeGeometry(
                  node.id,
                  LayoutRect(
                    left: geometry.left,
                    top: value,
                    width: geometry.width,
                    height: geometry.height,
                  ),
                ),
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
                value: geometry.width,
                min: 0.1,
                enabled: editable,
                onChanged: (value) => host.setNodeGeometry(
                  node.id,
                  LayoutRect(
                    left: geometry.left,
                    top: geometry.top,
                    width: value,
                    height: geometry.height,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NumericField(
                label: 'Depth (m)',
                value: geometry.height,
                min: 0.1,
                enabled: editable,
                onChanged: (value) => host.setNodeGeometry(
                  node.id,
                  LayoutRect(
                    left: geometry.left,
                    top: geometry.top,
                    width: geometry.width,
                    height: value,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        NumericField(
          label: 'Rotation (°)',
          value: rotation,
          min: -360,
          max: 360,
          step: 15,
          decimals: 0,
          enabled: editable,
          onChanged: (value) => host.setNodeRotation(node.id, value),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Locked'),
          value: node.isLocked,
          onChanged: state.mode == StudioMode.design
              ? (value) => host.setNodeLocked(node.id, value)
              : null,
        ),
        const Divider(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
              ),
              onPressed: node.isLocked || state.mode != StudioMode.design
                  ? null
                  : () => host.duplicateNodes([node.id]),
              icon: const Icon(Icons.copy_outlined, size: 16),
              label: const Text('Duplicate'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
              ),
              onPressed: state.mode == StudioMode.design
                  ? () => host.removeNodesCascade([node.id])
                  : null,
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Delete'),
            ),
          ],
        ),
        if (state.mode != StudioMode.design) ...[
          const SizedBox(height: 12),
          Text(
            'Operation Viewer is read-only for design properties.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _InspectorEmptyState extends StatelessWidget {
  const _InspectorEmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Select an element to inspect its design properties.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
}

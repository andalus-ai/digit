import 'package:flutter/material.dart';

import '../../application/digit_studio_host_controller.dart';
import '../../application/studio_state.dart';

/// Hierarchy-aware layer list backed by the paired host's canonical ordering.
class DigitStudioPairedLayerPanel extends StatelessWidget {
  const DigitStudioPairedLayerPanel({required this.host, super.key});

  final DigitStudioHostController host;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: host,
      builder: (context, _) {
        final entries = host.layerEntries;
        final selected = host.state.selectedNodeIds;
        if (entries.isEmpty) {
          return const Center(
            child: Semantics(
              liveRegion: true,
              child: Text('No elements in this layout.'),
            ),
          );
        }
        return ReorderableListView.builder(
          key: const ValueKey('paired-layer-list'),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: entries.length,
          onReorder: host.state.mode == StudioMode.design
              ? (oldIndex, newIndex) {
                  if (newIndex > oldIndex) newIndex--;
                  final order = entries.map((entry) => entry.id).toList();
                  final moved = order.removeAt(oldIndex);
                  order.insert(newIndex, moved);
                  host.reorderNodes(order);
                }
              : null,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final node = host.document.nodeById(entry.id);
            return ListTile(
              key: ValueKey(entry.id),
              selected: selected.contains(entry.id),
              minTileHeight: 56,
              contentPadding: EdgeInsets.only(
                left: 12 + entry.depth * 14,
                right: 8,
              ),
              leading: Tooltip(
                message:
                    'Reorder ${entry.label.isEmpty ? (node?.kind ?? entry.id) : entry.label}',
                child: ReorderableDragStartListener(
                  index: index,
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.drag_handle, size: 20),
                  ),
                ),
              ),
              title: Text(
                entry.label.isEmpty ? (node?.kind ?? entry.id) : entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: entry.parentId == null
                  ? null
                  : Text(
                      'Child of ${entry.parentId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
              trailing: node?.isLocked == true
                  ? const Icon(Icons.lock_outline, size: 16)
                  : null,
              onTap: () => host.setSelection([entry.id]),
            );
          },
        );
      },
    );
  }
}

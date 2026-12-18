import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/empty_state.dart';
import '../../application/repository_providers.dart';
import '../../application/studio_controller.dart';
import '../../domain/domain_preset.dart';

/// Prompts for a name, then saves the current layout via
/// `StudioController.saveToRepository()`. Distinct from "Export JSON" —
/// this is the Studio's own persistence (in-memory by default, or the
/// companion Quarkus backend if configured), not a portable file.
Future<void> showSaveLayoutDialog(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(studioControllerProvider.notifier);
  final currentName = ref.read(studioControllerProvider).schema.name;
  final nameController = TextEditingController(text: currentName);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Save layout'),
      content: TextField(
        controller: nameController,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save')),
      ],
    ),
  );
  if (confirmed != true) return;

  final trimmed = nameController.text.trim();
  if (trimmed.isNotEmpty) controller.renameLayout(trimmed);

  try {
    await controller.saveToRepository();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Layout saved')));
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $error')));
    }
  }
}

/// Lists layouts from `savedLayoutsProvider` with open/delete actions.
Future<void> showOpenLayoutDialog(BuildContext context) {
  return showDialog(context: context, builder: (_) => const _OpenLayoutDialog());
}

class _OpenLayoutDialog extends ConsumerWidget {
  const _OpenLayoutDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutsAsync = ref.watch(savedLayoutsProvider);

    return AlertDialog(
      title: const Text('Open saved layout'),
      content: SizedBox(
        width: 420,
        height: 360,
        child: layoutsAsync.when(
          data: (layouts) => layouts.isEmpty
              ? const EmptyState(icon: Icons.folder_open_outlined, message: 'No saved layouts yet.')
              : ListView.separated(
                  itemCount: layouts.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final layout = layouts[index];
                    return ListTile(
                      title: Text(layout.name),
                      subtitle: Text('${DomainPresets.byId(layout.domainType).label} · ${layout.elements.length} elements'),
                      onTap: () async {
                        await ref.read(studioControllerProvider.notifier).loadFromRepository(layout.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final confirmed = await confirmDialog(context, title: 'Delete "${layout.name}"?', destructive: true);
                          if (confirmed) await ref.read(studioControllerProvider.notifier).deleteFromRepository(layout.id);
                        },
                      ),
                    );
                  },
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(child: Text('Failed to load: $error')),
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

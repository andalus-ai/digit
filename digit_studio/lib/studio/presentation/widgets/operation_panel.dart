import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/studio_controller.dart';
import '../../domain/element_status.dart';
import '../theme/element_visuals.dart';

/// Read-only operational overview shown alongside the canvas in Operate
/// mode: a status legend, occupancy statistics, the selected element's
/// read-only details, and an optional simulated live-status feed useful
/// for demos before a real telemetry integration exists.
///
/// A real integration would call
/// `studioControllerProvider.notifier.setElementStatusSilently(id, status)`
/// from wherever sensor/ERP/WMS events arrive, instead of this widget's
/// [Timer]-based simulator.
class OperationPanel extends ConsumerStatefulWidget {
  const OperationPanel({super.key});

  @override
  ConsumerState<OperationPanel> createState() => _OperationPanelState();
}

class _OperationPanelState extends ConsumerState<OperationPanel> {
  Timer? _timer;
  bool _simulating = false;
  final _random = Random();

  void _toggleSimulation(bool enabled) {
    setState(() => _simulating = enabled);
    _timer?.cancel();
    if (!enabled) return;
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _randomizeOneStatus());
  }

  void _randomizeOneStatus() {
    final elements = ref.read(studioControllerProvider).schema.elements;
    if (elements.isEmpty) return;
    final target = elements[_random.nextInt(elements.length)];
    final next = ElementStatus.values[_random.nextInt(ElementStatus.values.length)];
    ref.read(studioControllerProvider.notifier).setElementStatusSilently(target.id, next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final schema = ref.watch(studioControllerProvider.select((s) => s.schema));
    final selected = ref.watch(studioControllerProvider.select((s) => s.selectedElement));

    final counts = <ElementStatus, int>{for (final s in ElementStatus.values) s: 0};
    for (final element in schema.elements) {
      counts[element.status] = (counts[element.status] ?? 0) + 1;
    }
    final total = schema.elements.length;
    final occupied = counts[ElementStatus.occupied] ?? 0;
    final utilization = total == 0 ? 0.0 : occupied / total;

    return Container(
      width: 280,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Operations', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          Text('Utilization', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: utilization, minHeight: 8),
          ),
          const SizedBox(height: 4),
          Text('${(utilization * 100).toStringAsFixed(0)}% occupied · $total elements'),
          const SizedBox(height: 16),
          Text('Status legend', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          for (final status in ElementStatus.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: ElementVisuals.statusColor(status), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(ElementVisuals.statusLabel(status))),
                  Text('${counts[status]}'),
                ],
              ),
            ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Simulate live updates'),
            subtitle: const Text('Demo only — wire a real feed via setElementStatusSilently().'),
            value: _simulating,
            onChanged: total == 0 ? null : _toggleSimulation,
          ),
          if (selected != null) ...[
            const Divider(height: 32),
            Text(
              selected.label.isEmpty ? selected.typeId : selected.label,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text('Type: ${selected.typeId}'),
            Text('Status: ${ElementVisuals.statusLabel(selected.status)}'),
            Text('Position: (${selected.position.x.toStringAsFixed(1)}, ${selected.position.y.toStringAsFixed(1)}) m'),
            Text('Size: ${selected.size.width.toStringAsFixed(1)} × ${selected.size.depth.toStringAsFixed(1)} m'),
            for (final entry in selected.properties.entries) Text('${entry.key}: ${entry.value}'),
          ],
        ],
      ),
    );
  }
}

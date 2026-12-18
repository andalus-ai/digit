import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/empty_state.dart';
import '../../../widgets/search_field.dart';
import '../../../widgets/section_label.dart';
import '../../../widgets/side_panel.dart';
import '../../application/studio_controller.dart';
import '../../domain/domain_preset.dart';
import '../theme/element_visuals.dart';

/// Draggable catalogue of element types for the active domain, grouped by
/// category and filterable by a search box. Drag a chip onto the canvas to
/// place it (click-and-drag authoring); the palette itself never mutates
/// the schema.
class ElementPalette extends ConsumerStatefulWidget {
  const ElementPalette({super.key});

  @override
  ConsumerState<ElementPalette> createState() => _ElementPaletteState();
}

class _ElementPaletteState extends ConsumerState<ElementPalette> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final domainType = ref.watch(studioControllerProvider.select((s) => s.schema.domainType));
    final preset = DomainPresets.byId(domainType);

    final filtered = _query.isEmpty
        ? preset.elementTypes
        : preset.elementTypes.where((t) => t.label.toLowerCase().contains(_query.toLowerCase())).toList();

    final byCategory = <String, List<ElementTypeDef>>{};
    for (final type in filtered) {
      byCategory.putIfAbsent(type.category, () => []).add(type);
    }

    return SidePanel(
      width: 220,
      children: [
        Text('Palette · ${preset.label}', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SearchField(hintText: 'Search elements…', onChanged: (value) => setState(() => _query = value)),
        if (byCategory.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyState(icon: Icons.search_off, message: 'No matching element types.'),
          ),
        for (final entry in byCategory.entries) ...[
          SectionLabel(entry.key),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final type in entry.value) _PaletteItem(type: type)]),
        ],
      ],
    );
  }
}

class _PaletteItem extends StatelessWidget {
  final ElementTypeDef type;

  const _PaletteItem({required this.type});

  @override
  Widget build(BuildContext context) {
    final color = ElementVisuals.colorFor(type.id);
    final icon = ElementVisuals.iconFor(type.id) ?? Icons.crop_square;

    final chip = Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(type.label, style: const TextStyle(fontSize: 12)),
      backgroundColor: color.withOpacity(0.12),
      side: BorderSide(color: color.withOpacity(0.5)),
    );

    return Draggable<ElementTypeDef>(
      data: type,
      feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.85, child: chip)),
      childWhenDragging: Opacity(opacity: 0.35, child: chip),
      child: Tooltip(message: 'Drag onto the canvas to place a ${type.label}', child: chip),
    );
  }
}

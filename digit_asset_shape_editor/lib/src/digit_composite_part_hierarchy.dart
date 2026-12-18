import 'package:alhambra_layout_shape/layout_asset_shape.dart';
import 'package:flutter/material.dart';

/// Accessible, callback-driven part hierarchy for one composite definition.
///
/// Selection is reported by stable part ID and survives reordering within the
/// same immutable composite asset version.
class LayoutCompositePartHierarchy extends StatelessWidget {
  const LayoutCompositePartHierarchy({
    required this.definition,
    required this.catalog,
    required this.selectedPartIds,
    required this.onSelectionChanged,
    super.key,
  });

  final LayoutCompositeShapeDefinition definition;
  final LayoutShapeCatalogSnapshot catalog;
  final Set<String> selectedPartIds;
  final ValueChanged<Set<String>> onSelectionChanged;

  String? _resolvedName(LayoutShapePart part) {
    for (final asset in catalog.shapes) {
      if (asset.reference.assetId == part.shape.assetId &&
          asset.reference.version == part.shape.version) {
        return asset.displayName;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    definition.validated();
    catalog.validate();
    if (definition.parts.any((part) => part.partId == null)) {
      throw StateError('Normalize legacy composite parts before rendering the hierarchy.');
    }
    final availableIds = definition.parts.map((part) => part.partId!).toSet();
    if (!availableIds.containsAll(selectedPartIds)) {
      throw StateError('Hierarchy selection contains unknown part IDs.');
    }
    return Semantics(
      container: true,
      label: 'Composite part hierarchy',
      child: ListView.builder(
        itemCount: definition.parts.length,
        itemBuilder: (context, index) {
          final part = definition.parts[index];
          final name = _resolvedName(part);
          final partId = part.partId!;
          final selected = selectedPartIds.contains(partId);
          return ListTile(
            key: ValueKey('composite-part-$partId'),
            selected: selected,
            leading: Checkbox(
              value: selected,
              onChanged: (checked) {
                final next = {...selectedPartIds};
                if (checked ?? false) {
                  next.add(partId);
                } else {
                  next.remove(partId);
                }
                onSelectionChanged(Set.unmodifiable(next));
              },
            ),
            title: Text(name ?? 'Missing shape asset'),
            subtitle: Text(
              '${part.shape.assetId} · v${part.shape.version}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: name == null
                ? const Tooltip(
                    message: 'The exact referenced asset version is unavailable',
                    child: Icon(Icons.warning_amber_rounded),
                  )
                : null,
            onTap: () {
              final next = {...selectedPartIds};
              if (!next.add(partId)) next.remove(partId);
              onSelectionChanged(Set.unmodifiable(next));
            },
          );
        },
      ),
    );
  }
}

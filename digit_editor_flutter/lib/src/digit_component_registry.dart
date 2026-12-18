import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/widgets.dart';

/// Builds one extension-owned visual node in the shared editor canvas.
typedef LayoutComponentBuilder = Widget Function(
  BuildContext context,
  LayoutNode node,
  bool selected,
);

/// Immutable, editor-instance-scoped component renderer registry.
///
/// Domain extensions own their kinds and renderers. The shared editor never
/// switches on POS, Dashboard or Restaurant component enums.
final class LayoutComponentDefinition {
  const LayoutComponentDefinition({
    required this.kind,
    required this.builder,
  });

  final String kind;
  final LayoutComponentBuilder builder;
}

final class LayoutComponentRegistry {
  LayoutComponentRegistry(Iterable<LayoutComponentDefinition> definitions)
      : _definitions = _index(definitions);

  final Map<String, LayoutComponentDefinition> _definitions;

  LayoutComponentDefinition? operator [](String kind) => _definitions[kind];

  Iterable<String> get kinds => _definitions.keys;

  static Map<String, LayoutComponentDefinition> _index(
    Iterable<LayoutComponentDefinition> definitions,
  ) {
    final result = <String, LayoutComponentDefinition>{};
    for (final definition in definitions) {
      final kind = definition.kind.trim();
      if (kind.isEmpty) {
        throw ArgumentError.value(definition.kind, 'kind');
      }
      if (result.containsKey(kind)) {
        throw ArgumentError.value(
          kind,
          'definitions',
          'Component kind is already registered.',
        );
      }
      result[kind] = definition;
    }
    return Map.unmodifiable(result);
  }
}

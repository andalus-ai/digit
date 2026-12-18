import 'dart:ui' show Canvas, Rect;

import 'package:alhambra_layout_core/layout_core.dart';

/// Paints one extension-owned component in document world coordinates.
///
/// [bounds] is the node's world-space rectangle. Implementations must not
/// mutate the document or retain the supplied canvas beyond this call.
typedef LayoutNodePainter = void Function(
  Canvas canvas,
  Rect bounds,
  LayoutNode node,
  bool selected,
  double scale,
);

/// One namespaced component kind and its extension-owned painter.
final class LayoutComponentRenderer {
  const LayoutComponentRenderer({
    required this.kind,
    required this.paint,
  });

  final String kind;
  final LayoutNodePainter paint;
}

/// Immutable renderer registry scoped to one editor instance.
///
/// POS, Dashboard and Restaurant should construct their own registries and pass
/// them to the shared canvas. There is intentionally no global mutable
/// registration mechanism and no universal component enum.
final class LayoutComponentRegistry {
  LayoutComponentRegistry(Iterable<LayoutComponentRenderer> renderers)
      : _renderers = _index(renderers);

  final Map<String, LayoutComponentRenderer> _renderers;

  LayoutComponentRenderer? rendererFor(String kind) => _renderers[kind];

  Iterable<String> get kinds => _renderers.keys;

  static Map<String, LayoutComponentRenderer> _index(
    Iterable<LayoutComponentRenderer> renderers,
  ) {
    final result = <String, LayoutComponentRenderer>{};
    for (final renderer in renderers) {
      final kind = renderer.kind.trim();
      if (kind.isEmpty) {
        throw ArgumentError.value(renderer.kind, 'kind');
      }
      if (result.containsKey(kind)) {
        throw ArgumentError.value(
          kind,
          'renderers',
          'Component kind is already registered.',
        );
      }
      result[kind] = renderer;
    }
    return Map.unmodifiable(result);
  }
}

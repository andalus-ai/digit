import 'package:alhambra_layout_core/layout_core.dart';

import 'layout_shape_asset_codec.dart';

final class LayoutShapeCatalogLimits {
  const LayoutShapeCatalogLimits({
    this.maxShapes = 10000,
    this.maxCommandsPerShape = 20000,
    this.maxPartsPerComposite = 1000,
    this.maxDependencyDepth = 32,
  });

  final int maxShapes;
  final int maxCommandsPerShape;
  final int maxPartsPerComposite;
  final int maxDependencyDepth;

  void validate() {
    if (maxShapes <= 0 || maxCommandsPerShape <= 0 ||
        maxPartsPerComposite <= 0 || maxDependencyDepth <= 0) {
      throw ArgumentError('Shape catalog limits must be positive.');
    }
  }
}

/// Immutable host-supplied catalog snapshot. Composite dependencies are
/// version-pinned and must form a bounded acyclic graph.
final class LayoutShapeCatalogSnapshot {
  LayoutShapeCatalogSnapshot({
    required Iterable<LayoutShapeAssetDefinition> shapes,
    this.limits = const LayoutShapeCatalogLimits(),
  }) : shapes = List.unmodifiable(shapes) {
    validate();
  }

  final List<LayoutShapeAssetDefinition> shapes;
  final LayoutShapeCatalogLimits limits;

  LayoutShapeCatalogSnapshot validate() {
    limits.validate();
    if (shapes.length > limits.maxShapes) {
      throw ArgumentError('Shape catalog exceeds its configured size.');
    }
    final byReference = <String, LayoutShapeAssetDefinition>{};
    for (final shape in shapes) {
      shape.reference.validate();
      switch (shape) {
        case LayoutPathShapeAsset(:final definition):
          definition.validated();
          if (definition.commands.length > limits.maxCommandsPerShape) {
            throw ArgumentError('Path shape exceeds the command limit.');
          }
        case LayoutCompositeShapeAsset(:final definition):
          definition.validated();
          _validatePublishedPartIds(definition);
          if (definition.parts.length > limits.maxPartsPerComposite) {
            throw ArgumentError('Composite shape exceeds the part limit.');
          }
      }
      final key = _key(shape.reference);
      if (byReference.containsKey(key)) {
        throw ArgumentError('Shape asset references must be unique within a catalog snapshot.');
      }
      byReference[key] = shape;
    }

    final visiting = <String>{};
    final visited = <String>{};
    void visit(String key, int depth) {
      if (depth > limits.maxDependencyDepth) {
        throw ArgumentError('Composite shape dependency depth exceeded.');
      }
      if (visiting.contains(key)) throw ArgumentError('Composite shape dependency cycle detected.');
      if (!visited.add(key)) return;
      visiting.add(key);
      final current = byReference[key]!;
      if (current case LayoutCompositeShapeAsset(:final definition)) {
        for (final part in definition.parts) {
          final childKey = _key(part.shape);
          if (!byReference.containsKey(childKey)) {
            throw ArgumentError('Composite references an unknown shape version: $childKey.');
          }
          visit(childKey, depth + 1);
        }
      }
      visiting.remove(key);
    }

    for (final key in byReference.keys) {
      if (!visited.contains(key)) visit(key, 1);
    }
    return this;
  }
}

void _validatePublishedPartIds(LayoutCompositeShapeDefinition definition) {
  final ids = <String>{};
  for (final part in definition.parts) {
    final id = part.partId;
    if (id == null || id.trim().isEmpty || !ids.add(id)) {
      throw ArgumentError(
        'Published composite parts require unique, nonblank stable part IDs.',
      );
    }
  }
}

String _key(LayoutAssetReference reference) =>
    '${reference.assetId}@${reference.version}';

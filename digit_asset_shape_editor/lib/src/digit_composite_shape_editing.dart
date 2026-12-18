import 'package:alhambra_layout_core/layout_core.dart';

/// Immutable editing operations for unpublished composite shape definitions.
///
/// Every operation preserves the exact child asset ID/version references.
/// The host is responsible for publishing the returned definition as a new
/// immutable asset version and committing it to its own undo/history stack.
abstract final class LayoutCompositeShapeEditing {
  static LayoutCompositeShapeDefinition updatePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
    double? left,
    double? top,
    double? width,
    double? height,
    double? rotationDegrees,
  }) {
    source.validated();
    _checkIndex(source, partIndex);
    final old = source.parts[partIndex];
    final parts = [...source.parts];
    parts[partIndex] = LayoutShapePart(
      partId: old.partId,
      shape: old.shape,
      left: left ?? old.left,
      top: top ?? old.top,
      width: width ?? old.width,
      height: height ?? old.height,
      rotationDegrees: rotationDegrees ?? old.rotationDegrees,
    );
    return _copy(source, parts);
  }

  static LayoutCompositeShapeDefinition movePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
    required double dx,
    required double dy,
  }) {
    if (!dx.isFinite || !dy.isFinite) {
      throw ArgumentError('Part movement must be finite.');
    }
    final part = _part(source, partIndex);
    return updatePart(
      source,
      partIndex: partIndex,
      left: part.left + dx,
      top: part.top + dy,
    );
  }

  static LayoutCompositeShapeDefinition resizePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
    required double width,
    required double height,
  }) => updatePart(
    source,
    partIndex: partIndex,
    width: width,
    height: height,
  );

  static LayoutCompositeShapeDefinition rotatePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
    required double rotationDegrees,
  }) => updatePart(
    source,
    partIndex: partIndex,
    rotationDegrees: rotationDegrees,
  );

  static LayoutCompositeShapeDefinition addPart(
    LayoutCompositeShapeDefinition source,
    LayoutShapePart part,
  ) {
    source.validated();
    part.validate();
    if (part.partId == null) {
      throw ArgumentError('New composite parts require a host-generated partId.');
    }
    return _copy(source, [...source.parts, part]);
  }

  static LayoutCompositeShapeDefinition removePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
  }) {
    source.validated();
    _checkIndex(source, partIndex);
    if (source.parts.length == 1) {
      throw StateError('A composite must contain at least one part.');
    }
    final parts = [...source.parts]..removeAt(partIndex);
    return _copy(source, parts);
  }

  static LayoutCompositeShapeDefinition duplicatePart(
    LayoutCompositeShapeDefinition source, {
    required int partIndex,
    required String newPartId,
    double offset = 0.025,
  }) {
    if (newPartId.trim().isEmpty) {
      throw ArgumentError.value(newPartId, 'newPartId');
    }
    if (!offset.isFinite || offset < 0) {
      throw ArgumentError.value(offset, 'offset');
    }
    final part = _part(source, partIndex);
    final left = part.left + offset;
    final top = part.top + offset;
    if (left + part.width > 1 || top + part.height > 1) {
      throw ArgumentError('Duplicated part would exceed composite bounds.');
    }
    return addPart(source, LayoutShapePart(
      partId: newPartId,
      shape: part.shape,
      left: left,
      top: top,
      width: part.width,
      height: part.height,
      rotationDegrees: part.rotationDegrees,
    ));
  }

  static LayoutCompositeShapeDefinition reorderPart(
    LayoutCompositeShapeDefinition source, {
    required int fromIndex,
    required int toIndex,
  }) {
    source.validated();
    _checkIndex(source, fromIndex);
    _checkIndex(source, toIndex);
    final parts = [...source.parts];
    final part = parts.removeAt(fromIndex);
    parts.insert(toIndex, part);
    return _copy(source, parts);
  }

  static LayoutCompositeShapeDefinition alignLeft(
    LayoutCompositeShapeDefinition source,
  ) {
    source.validated();
    final edge = source.parts.map((part) => part.left).reduce(_min);
    return _mapParts(source, (part) => LayoutShapePart(
      partId: part.partId,
      shape: part.shape, left: edge, top: part.top,
      width: part.width, height: part.height,
      rotationDegrees: part.rotationDegrees,
    ));
  }

  static LayoutCompositeShapeDefinition alignTop(
    LayoutCompositeShapeDefinition source,
  ) {
    source.validated();
    final edge = source.parts.map((part) => part.top).reduce(_min);
    return _mapParts(source, (part) => LayoutShapePart(
      partId: part.partId,
      shape: part.shape, left: part.left, top: edge,
      width: part.width, height: part.height,
      rotationDegrees: part.rotationDegrees,
    ));
  }

  static LayoutCompositeShapeDefinition distributeHorizontally(
    LayoutCompositeShapeDefinition source,
  ) => _distribute(source, horizontal: true);

  static LayoutCompositeShapeDefinition distributeVertically(
    LayoutCompositeShapeDefinition source,
  ) => _distribute(source, horizontal: false);

  static LayoutCompositeShapeDefinition _distribute(
    LayoutCompositeShapeDefinition source, {
    required bool horizontal,
  }) {
    source.validated();
    if (source.parts.length < 3) {
      throw ArgumentError('Distribution requires at least three parts.');
    }
    final indexed = source.parts.indexed.toList()
      ..sort((a, b) => horizontal
          ? a.$2.left.compareTo(b.$2.left)
          : a.$2.top.compareTo(b.$2.top));
    final first = indexed.first.$2;
    final last = indexed.last.$2;
    final start = horizontal ? first.left : first.top;
    final end = horizontal
        ? last.left + last.width
        : last.top + last.height;
    final totalSize = indexed.fold<double>(
      0,
      (sum, entry) => sum + (horizontal ? entry.$2.width : entry.$2.height),
    );
    final gap = (end - start - totalSize) / (indexed.length - 1);
    if (gap < 0) {
      throw ArgumentError('Parts overlap too much to distribute without changing size.');
    }
    final parts = [...source.parts];
    var cursor = start;
    for (final entry in indexed) {
      final old = entry.$2;
      parts[entry.$1] = LayoutShapePart(
        partId: old.partId,
        shape: old.shape,
        left: horizontal ? cursor : old.left,
        top: horizontal ? old.top : cursor,
        width: old.width,
        height: old.height,
        rotationDegrees: old.rotationDegrees,
      );
      cursor += (horizontal ? old.width : old.height) + gap;
    }
    return _copy(source, parts);
  }

  static LayoutCompositeShapeDefinition _mapParts(
    LayoutCompositeShapeDefinition source,
    LayoutShapePart Function(LayoutShapePart) transform,
  ) => _copy(source, source.parts.map(transform).toList());

  static LayoutCompositeShapeDefinition _copy(
    LayoutCompositeShapeDefinition source,
    Iterable<LayoutShapePart> parts,
  ) {
    final candidate = LayoutCompositeShapeDefinition(
      reference: source.reference,
      displayName: source.displayName,
      description: source.description,
      parts: parts,
    ).validated();
    if (candidate.parts.any((part) => part.partId == null)) {
      throw StateError(
        'Normalize legacy composite parts with withStablePartIds before editing.',
      );
    }
    return candidate;
  }

  static LayoutShapePart _part(
    LayoutCompositeShapeDefinition source,
    int index,
  ) {
    source.validated();
    _checkIndex(source, index);
    return source.parts[index];
  }

  static void _checkIndex(LayoutCompositeShapeDefinition source, int index) {
    if (index < 0 || index >= source.parts.length) {
      throw RangeError.index(index, source.parts, 'partIndex');
    }
  }

  static double _min(double a, double b) => a < b ? a : b;
}

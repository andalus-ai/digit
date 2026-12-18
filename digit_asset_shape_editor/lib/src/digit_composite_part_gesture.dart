import 'dart:math' as math;

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:alhambra_layout_shape/layout_asset_shape.dart';

/// Handles available around a selected composite part.
enum LayoutCompositePartHandle {
  move,
  topLeft,
  topRight,
  bottomRight,
  bottomLeft,
  rotate,
}

/// Converts shared-canvas world coordinates into normalized composite space.
class LayoutCompositePartGesture {
  LayoutCompositePartGesture({
    required this.definition,
    required this.partIndex,
    required this.nodeGeometry,
    required this.handle,
    required LayoutPoint startWorldPointer,
    this.snapDivisions,
  }) : _base = _validateStableDefinition(definition),
       _startPointer = _toNormalized(startWorldPointer, nodeGeometry),
       _nodeGeometry = nodeGeometry.validated(),
       _original = _partAt(definition, partIndex),
       _handle = handle,
       _draft = definition {
    if (snapDivisions != null && snapDivisions! < 1) {
      throw ArgumentError.value(snapDivisions, 'snapDivisions');
    }
    _startAngle = _angle(_original, _startPointer);
  }

  final LayoutCompositeShapeDefinition _base;
  final int partIndex;
  final LayoutRect _nodeGeometry;
  final LayoutCompositePartHandle _handle;
  final LayoutPoint _startPointer;
  final LayoutShapePart _original;
  final int? snapDivisions;
  late final double _startAngle;
  late final LayoutPoint _startResizePointer = _toPartLocal(_startPointer, _original);
  LayoutCompositeShapeDefinition _draft;
  bool _finished = false;

  LayoutCompositeShapeDefinition get draft => _draft;
  bool get isFinished => _finished;

  static LayoutCompositeShapeDefinition _validateStableDefinition(
    LayoutCompositeShapeDefinition definition,
  ) {
    final validated = definition.validated();
    final ids = <String>{};
    for (final part in validated.parts) {
      final id = part.partId;
      if (id == null || id.trim().isEmpty || !ids.add(id)) {
        throw ArgumentError(
          'Composite gestures require unique, nonblank stable part IDs.',
        );
      }
    }
    return validated;
  }

  static LayoutShapePart _partAt(
    LayoutCompositeShapeDefinition definition,
    int index,
  ) {
    if (index < 0 || index >= definition.parts.length) {
      throw RangeError.index(index, definition.parts, 'partIndex');
    }
    return definition.parts[index];
  }

  static LayoutPoint _toNormalized(LayoutPoint point, LayoutRect rect) {
    rect.validated();
    if (rect.width <= 0 || rect.height <= 0) {
      throw ArgumentError('Composite node geometry must have positive dimensions.');
    }
    if (!point.x.isFinite || !point.y.isFinite) {
      throw ArgumentError('Pointer coordinates must be finite.');
    }
    return LayoutPoint((point.x - rect.left) / rect.width,
        (point.y - rect.top) / rect.height);
  }

  static double _angle(LayoutShapePart part, LayoutPoint point) =>
      math.atan2(point.y - (part.top + part.height / 2),
          point.x - (part.left + part.width / 2));

  double _snap(double value) {
    final divisions = snapDivisions;
    return divisions == null ? value : (value * divisions).round() / divisions;
  }

  LayoutCompositeShapeDefinition update(LayoutPoint currentWorldPointer) {
    if (_finished) throw StateError('Gesture is already finished.');
    final current = _toNormalized(currentWorldPointer, _nodeGeometry);
    final dx = current.x - _startPointer.x;
    final dy = current.y - _startPointer.y;
    LayoutShapePart next;
    switch (_handle) {
      case LayoutCompositePartHandle.move:
        next = LayoutShapePart(
          partId: _original.partId,
          shape: _original.shape,
          left: _snap(_original.left + dx),
          top: _snap(_original.top + dy),
          width: _original.width,
          height: _original.height,
          rotationDegrees: _original.rotationDegrees,
        );
      case LayoutCompositePartHandle.rotate:
        final angle = _angle(_original, current);
        final delta = (angle - _startAngle) * 180 / math.pi;
        next = LayoutShapePart(
          partId: _original.partId,
          shape: _original.shape,
          left: _original.left,
          top: _original.top,
          width: _original.width,
          height: _original.height,
          rotationDegrees: _original.rotationDegrees + delta,
        );
      case LayoutCompositePartHandle.topLeft:
      case LayoutCompositePartHandle.topRight:
      case LayoutCompositePartHandle.bottomRight:
      case LayoutCompositePartHandle.bottomLeft:
        next = _resize(current);
    }
    final parts = [..._base.parts];
    parts[partIndex] = next;
    _draft = LayoutCompositeShapeDefinition(
      reference: _base.reference,
      displayName: _base.displayName,
      description: _base.description,
      parts: parts,
    ).validated();
    return _draft;
  }

  static LayoutPoint _toPartLocal(LayoutPoint point, LayoutShapePart part) {
    final radians = -part.rotationDegrees * math.pi / 180;
    final cx = part.left + part.width / 2;
    final cy = part.top + part.height / 2;
    final dx = point.x - cx;
    final dy = point.y - cy;
    return LayoutPoint(
      cx + dx * math.cos(radians) - dy * math.sin(radians),
      cy + dx * math.sin(radians) + dy * math.cos(radians),
    );
  }

  LayoutShapePart _resize(LayoutPoint current) {
    final p = _original;
    final local = _toPartLocal(current, p);
    final deltaX = local.x - _startResizePointer.x;
    final deltaY = local.y - _startResizePointer.y;
    final movesLeft = _handle == LayoutCompositePartHandle.topLeft ||
        _handle == LayoutCompositePartHandle.bottomLeft;
    final movesTop = _handle == LayoutCompositePartHandle.topLeft ||
        _handle == LayoutCompositePartHandle.topRight;
    final originalMovingX = movesLeft ? p.left : p.left + p.width;
    final originalMovingY = movesTop ? p.top : p.top + p.height;
    final fixedX = movesLeft ? p.left + p.width : p.left;
    final fixedY = movesTop ? p.top + p.height : p.top;
    final movingX = _snap(originalMovingX + deltaX);
    final movingY = _snap(originalMovingY + deltaY);
    final left = math.min(fixedX, movingX);
    final top = math.min(fixedY, movingY);
    final width = (fixedX - movingX).abs();
    final height = (fixedY - movingY).abs();
    return LayoutShapePart(
      partId: p.partId,
      shape: p.shape,
      left: left,
      top: top,
      width: width,
      height: height,
      rotationDegrees: p.rotationDegrees,
    );
  }

  LayoutCompositeShapeDefinition finish() {
    if (_finished) throw StateError('Gesture is already finished.');
    _finished = true;
    return _draft;
  }

  void cancel() {
    if (_finished) throw StateError('Gesture is already finished.');
    _finished = true;
  }
}

import 'package:alhambra_layout_core/layout_core.dart';

import 'layout_snap.dart';

/// The corner dragged during a single-node resize gesture.
enum LayoutResizeHandle { topLeft, topRight, bottomLeft, bottomRight }

/// Minimum/maximum logical dimensions for a resizable node.
final class LayoutResizeConstraints {
  const LayoutResizeConstraints({
    this.minWidth = 16,
    this.minHeight = 16,
    this.maxWidth,
    this.maxHeight,
  });

  final double minWidth;
  final double minHeight;
  final double? maxWidth;
  final double? maxHeight;

  void validate() {
    if (!minWidth.isFinite || !minHeight.isFinite ||
        minWidth <= 0 || minHeight <= 0) {
      throw ArgumentError('Minimum dimensions must be finite and positive.');
    }
    if (maxWidth != null &&
        (!maxWidth!.isFinite || maxWidth! < minWidth)) {
      throw ArgumentError.value(maxWidth, 'maxWidth');
    }
    if (maxHeight != null &&
        (!maxHeight!.isFinite || maxHeight! < minHeight)) {
      throw ArgumentError.value(maxHeight, 'maxHeight');
    }
  }
}

/// Pure geometry for resizing around the opposite, fixed corner.
///
/// Pointer deltas are expressed in world coordinates. Grid snapping applies to
/// the dragged edges; the opposite corner remains fixed. This helper never
/// mutates a document or a domain entity.
LayoutRect resizeLayoutRect({
  required LayoutRect original,
  required LayoutResizeHandle handle,
  required double deltaX,
  required double deltaY,
  LayoutResizeConstraints constraints = const LayoutResizeConstraints(),
  LayoutSnapSettings? snapSettings,
}) {
  original.validated();
  constraints.validate();
  final snapping = snapSettings ?? LayoutSnapSettings();
  if (!deltaX.isFinite || !deltaY.isFinite) {
    throw ArgumentError('Resize deltas must be finite.');
  }

  final movesLeft = handle == LayoutResizeHandle.topLeft ||
      handle == LayoutResizeHandle.bottomLeft;
  final movesTop = handle == LayoutResizeHandle.topLeft ||
      handle == LayoutResizeHandle.topRight;

  var left = original.left;
  var top = original.top;
  var right = original.right;
  var bottom = original.bottom;

  if (movesLeft) {
    final target = snapping.snapPoint(
      LayoutPoint(original.left + deltaX, original.top),
    ).x;
    final minLeft = original.right -
        (constraints.maxWidth ?? double.infinity);
    final maxLeft = original.right - constraints.minWidth;
    left = target.clamp(minLeft, maxLeft).toDouble();
  } else {
    final target = snapping.snapPoint(
      LayoutPoint(original.right + deltaX, original.top),
    ).x;
    final minRight = original.left + constraints.minWidth;
    final maxRight = original.left +
        (constraints.maxWidth ?? double.infinity);
    right = target.clamp(minRight, maxRight).toDouble();
  }

  if (movesTop) {
    final target = snapping.snapPoint(
      LayoutPoint(original.left, original.top + deltaY),
    ).y;
    final minTop = original.bottom -
        (constraints.maxHeight ?? double.infinity);
    final maxTop = original.bottom - constraints.minHeight;
    top = target.clamp(minTop, maxTop).toDouble();
  } else {
    final target = snapping.snapPoint(
      LayoutPoint(original.left, original.bottom + deltaY),
    ).y;
    final minBottom = original.top + constraints.minHeight;
    final maxBottom = original.top +
        (constraints.maxHeight ?? double.infinity);
    bottom = target.clamp(minBottom, maxBottom).toDouble();
  }

  return LayoutRect(
    left: left,
    top: top,
    width: right - left,
    height: bottom - top,
  ).validated();
}

import 'package:alhambra_layout_core/layout_core.dart';

import 'editor_selection.dart';

/// Orientation of an editor alignment guide.
enum LayoutAlignmentAxis { vertical, horizontal }

/// A transient guide in world coordinates; it is never persisted in a document.
final class LayoutAlignmentGuide {
  const LayoutAlignmentGuide({
    required this.axis,
    required this.position,
    required this.start,
    required this.end,
  });

  final LayoutAlignmentAxis axis;
  final double position;
  final double start;
  final double end;
}

/// Result of applying smart alignment snapping to a proposed group translation.
final class LayoutAlignmentResult {
  LayoutAlignmentResult({
    required this.delta,
    Iterable<LayoutAlignmentGuide> guides = const [],
  }) : guides = List.unmodifiable(guides);

  final LayoutPoint delta;
  final List<LayoutAlignmentGuide> guides;
}

/// Aligns the moving selection's edges and centers to unselected node edges
/// and centers, within a world-space threshold.
final class LayoutAlignmentSnapper {
  const LayoutAlignmentSnapper();

  LayoutAlignmentResult snapMove({
    required LayoutDocument document,
    required EditorSelection selection,
    required LayoutPoint proposedDelta,
    double threshold = 8,
  }) {
    proposedDelta.validated();
    if (!threshold.isFinite || threshold < 0) {
      throw ArgumentError.value(threshold, 'threshold');
    }
    final selectedBounds = selection.boundsIn(document);
    if (selectedBounds == null || threshold == 0) {
      return LayoutAlignmentResult(delta: proposedDelta);
    }
    final selectedIds = selection.nodeIds.toSet();
    final targets = document.nodes
        .where((node) => !selectedIds.contains(node.id))
        .map((node) => node.visualBounds)
        .toList(growable: false);

    final x = _bestAxisMatch(
      moving: [
        selectedBounds.left + proposedDelta.x,
        selectedBounds.left + selectedBounds.width / 2 + proposedDelta.x,
        selectedBounds.right + proposedDelta.x,
      ],
      targets: targets,
      horizontalAxis: true,
      threshold: threshold,
    );
    final y = _bestAxisMatch(
      moving: [
        selectedBounds.top + proposedDelta.y,
        selectedBounds.top + selectedBounds.height / 2 + proposedDelta.y,
        selectedBounds.bottom + proposedDelta.y,
      ],
      targets: targets,
      horizontalAxis: false,
      threshold: threshold,
    );

    final guides = <LayoutAlignmentGuide>[];
    if (x != null) {
      final movingTop = selectedBounds.top + proposedDelta.y + (y?.correction ?? 0);
      final movingBottom = selectedBounds.bottom + proposedDelta.y + (y?.correction ?? 0);
      guides.add(LayoutAlignmentGuide(
        axis: LayoutAlignmentAxis.vertical,
        position: x.target,
        start: movingTop < x.targetRect.top ? movingTop : x.targetRect.top,
        end: movingBottom > x.targetRect.bottom ? movingBottom : x.targetRect.bottom,
      ));
    }
    if (y != null) {
      final movingLeft = selectedBounds.left + proposedDelta.x + (x?.correction ?? 0);
      final movingRight = selectedBounds.right + proposedDelta.x + (x?.correction ?? 0);
      guides.add(LayoutAlignmentGuide(
        axis: LayoutAlignmentAxis.horizontal,
        position: y.target,
        start: movingLeft < y.targetRect.left ? movingLeft : y.targetRect.left,
        end: movingRight > y.targetRect.right ? movingRight : y.targetRect.right,
      ));
    }

    return LayoutAlignmentResult(
      delta: LayoutPoint(
        proposedDelta.x + (x?.correction ?? 0),
        proposedDelta.y + (y?.correction ?? 0),
      ),
      guides: guides,
    );
  }
}

({double correction, double target, LayoutRect targetRect})? _bestAxisMatch({
  required List<double> moving,
  required List<LayoutRect> targets,
  required bool horizontalAxis,
  required double threshold,
}) {
  ({double correction, double target, LayoutRect targetRect, double distance})?
      best;
  for (final rect in targets) {
    final targetFeatures = horizontalAxis
        ? [rect.left, rect.left + rect.width / 2, rect.right]
        : [rect.top, rect.top + rect.height / 2, rect.bottom];
    for (final movingValue in moving) {
      for (final targetValue in targetFeatures) {
        final correction = targetValue - movingValue;
        final distance = correction.abs();
        if (distance <= threshold &&
            (best == null || distance < best.distance)) {
          best = (
            correction: correction,
            target: targetValue,
            targetRect: rect,
            distance: distance,
          );
        }
      }
    }
  }
  if (best == null) return null;
  return (
    correction: best.correction,
    target: best.target,
    targetRect: best.targetRect,
  );
}

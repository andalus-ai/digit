import 'package:alhambra_layout_core/layout_core.dart';

import 'editor_selection.dart';
import 'layout_snap.dart';

/// A transient, cancelable gesture that commits as one document-history step.
final class LayoutGesture {
  LayoutGesture._({
    required this.base,
    required this.nodeIds,
    required this.snapSettings,
  }) : draft = base;

  factory LayoutGesture.move({
    required LayoutDocument document,
    required EditorSelection selection,
    required LayoutSnapSettings snapSettings,
  }) {
    if (selection.isEmpty) throw ArgumentError('A move requires a selection.');
    final knownIds = document.nodes.map((node) => node.id).toSet();
    if (selection.nodeIds.any((id) => !knownIds.contains(id))) {
      throw ArgumentError('Selection contains nodes outside the document.');
    }
    return LayoutGesture._(
      base: document,
      nodeIds: selection.nodeIds,
      snapSettings: snapSettings,
    );
  }

  final LayoutDocument base;
  LayoutDocument draft;
  final List<String> nodeIds;
  final LayoutSnapSettings snapSettings;
  bool _finished = false;

  bool get isFinished => _finished;

  /// Recomputes from the original snapshot to avoid cumulative pointer drift.
  LayoutDocument updateMove(double deltaX, double deltaY) {
    _ensureActive();
    if (!deltaX.isFinite || !deltaY.isFinite) {
      throw ArgumentError('Gesture deltas must be finite.');
    }
    final delta = snapSettings.snapPoint(LayoutPoint(deltaX, deltaY));
    final selectedIds = nodeIds.toSet();
    final nextNodes = base.nodes.map((node) {
      if (!selectedIds.contains(node.id)) return node;
      final geometry = LayoutRect(
        left: node.geometry.left + delta.x,
        top: node.geometry.top + delta.y,
        width: node.geometry.width,
        height: node.geometry.height,
      ).validated();
      return node.copyWith(geometry: geometry);
    }).toList(growable: false);
    draft = LayoutDocument(
      id: base.id,
      nodes: nextNodes,
      revision: base.revision + 1,
    );
    return draft;
  }

  /// Resizes one selected node in world coordinates.
  LayoutDocument updateResize(String nodeId, LayoutRect proposedGeometry) {
    _ensureActive();
    if (nodeIds.length != 1 || nodeIds.single != nodeId) {
      throw ArgumentError('Resize gesture must target its single selected node.');
    }
    final snapped = proposedGeometry.validated();
    final nextNodes = base.nodes.map((node) {
      return node.id == nodeId ? node.copyWith(geometry: snapped) : node;
    }).toList(growable: false);
    draft = LayoutDocument(
      id: base.id,
      nodes: nextNodes,
      revision: base.revision + 1,
    );
    return draft;
  }

  /// Returns the draft for one atomic commit to LayoutDocumentHistory.
  LayoutDocument finish() {
    _ensureActive();
    _finished = true;
    return draft;
  }

  LayoutDocument cancel() {
    _ensureActive();
    _finished = true;
    return base;
  }

  void _ensureActive() {
    if (_finished) throw StateError('Gesture has already finished.');
  }
}

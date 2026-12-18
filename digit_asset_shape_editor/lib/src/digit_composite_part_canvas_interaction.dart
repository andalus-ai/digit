import 'dart:math' as math;

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:alhambra_layout_editor/layout_editor.dart';
import 'package:alhambra_layout_shape/layout_asset_shape.dart';
import 'package:flutter/foundation.dart';

import 'layout_composite_part_gesture.dart';
import 'layout_shape_editor_extension.dart';

/// Connects a composite asset to the shared canvas custom-gesture hooks.
///
/// Pass [start], [update], [finish] and [cancel] directly to
/// [LayoutEditorCanvas]'s corresponding custom gesture callbacks.
class LayoutCompositePartCanvasInteraction {
  LayoutCompositePartCanvasInteraction({
    required this.catalog,
    required this.onPreviewChanged,
    required this.onCommitted,
    this.onSelectedPartChanged,
    this.onSelectedPartIdChanged,
    this.handleHitRadius = 0.025,
    this.rotationHandleOffset = 0.075,
    this.snapDivisions,
  }) {
    catalog.validate();
    if (!handleHitRadius.isFinite || handleHitRadius <= 0 ||
        !rotationHandleOffset.isFinite || rotationHandleOffset <= 0) {
      throw ArgumentError('Handle dimensions must be finite and positive.');
    }
  }

  final LayoutShapeCatalogSnapshot catalog;
  final ValueChanged<LayoutCompositeShapeDefinition> onPreviewChanged;
  final ValueChanged<LayoutCompositeShapeDefinition> onCommitted;
  final ValueChanged<int>? onSelectedPartChanged;
  final ValueChanged<String?>? onSelectedPartIdChanged;
  final double handleHitRadius;
  final double rotationHandleOffset;
  final int? snapDivisions;

  LayoutCompositePartGesture? _gesture;
  int? _partIndex;
  LayoutRect? _nodeGeometry;
  double _nodeRotation = 0;
  double _pivotX = 0.5;
  double _pivotY = 0.5;

  int? get selectedPartIndex => _partIndex;
  bool get isActive => _gesture != null;

  bool start(
    LayoutDocument document,
    List<String> selectedNodeIds,
    LayoutPoint worldPointer,
  ) {
    if (selectedNodeIds.length != 1 || _gesture != null) return false;
    final node = document.nodeById(selectedNodeIds.single);
    if (node == null || !node.isVisible || node.isLocked ||
        node.kind != layoutShapeAssetNodeKind) return false;
    final assetId = node.properties[layoutShapeAssetIdProperty];
    final version = node.properties[layoutShapeAssetVersionProperty];
    if (assetId is! String || version is! int) return false;
    LayoutCompositeShapeDefinition? definition;
    for (final asset in catalog.shapes) {
      if (asset.reference.assetId == assetId &&
          asset.reference.version == version &&
          asset is LayoutCompositeShapeAsset) {
        definition = asset.definition;
        break;
      }
    }
    if (definition == null) return false;

    final localPointer = _toNodeLocal(worldPointer, node);
    final normalized = LayoutPoint(
      (localPointer.x - node.geometry.left) / node.geometry.width,
      (localPointer.y - node.geometry.top) / node.geometry.height,
    );
    final hit = _hitPart(definition, normalized);
    if (hit == null) return false;
    _partIndex = hit.$1;
    _nodeGeometry = node.geometry;
    _nodeRotation = node.transform.rotationDegrees;
    _pivotX = node.transform.pivotX;
    _pivotY = node.transform.pivotY;
    _gesture = LayoutCompositePartGesture(
      definition: definition,
      partIndex: hit.$1,
      nodeGeometry: node.geometry,
      handle: hit.$2,
      startWorldPointer: LayoutPoint(localPointer.x, localPointer.y),
      snapDivisions: snapDivisions,
    );
    onSelectedPartChanged?.call(hit.$1);
    onSelectedPartIdChanged?.call(definition.parts[hit.$1].partId);
    return true;
  }

  void update(LayoutPoint worldPointer) {
    final gesture = _gesture;
    final node = _nodeGeometry;
    if (gesture == null || node == null) return;
    final local = _rotatePointer(worldPointer, node, -_nodeRotation,
        pivotX: _pivotX, pivotY: _pivotY);
    onPreviewChanged(gesture.update(local));
  }

  void finish() {
    final gesture = _gesture;
    if (gesture == null) return;
    final result = gesture.finish();
    _clear();
    onCommitted(result);
  }

  void cancel() {
    final gesture = _gesture;
    if (gesture == null) return;
    gesture.cancel();
    _clear();
  }

  (int, LayoutCompositePartHandle)? _hitPart(
    LayoutCompositeShapeDefinition definition,
    LayoutPoint point,
  ) {
    for (var index = definition.parts.length - 1; index >= 0; index--) {
      final part = definition.parts[index];
      final radians = -part.rotationDegrees * math.pi / 180;
      final cx = part.left + part.width / 2;
      final cy = part.top + part.height / 2;
      final dx = point.x - cx;
      final dy = point.y - cy;
      final local = LayoutPoint(
        cx + dx * math.cos(radians) - dy * math.sin(radians),
        cy + dx * math.sin(radians) + dy * math.cos(radians),
      );
      final corners = <(double, double, LayoutCompositePartHandle)>[
        (part.left, part.top, LayoutCompositePartHandle.topLeft),
        (part.left + part.width, part.top, LayoutCompositePartHandle.topRight),
        (part.left + part.width, part.top + part.height,
            LayoutCompositePartHandle.bottomRight),
        (part.left, part.top + part.height,
            LayoutCompositePartHandle.bottomLeft),
      ];
      for (final corner in corners) {
        if ((local.x - corner.$1).abs() <= handleHitRadius &&
            (local.y - corner.$2).abs() <= handleHitRadius) {
          return (index, corner.$3);
        }
      }
      if ((local.x - cx).abs() <= part.width / 2 &&
          (local.y - (part.top - rotationHandleOffset)).abs() <= handleHitRadius) {
        return (index, LayoutCompositePartHandle.rotate);
      }
      if (local.x >= part.left && local.x <= part.left + part.width &&
          local.y >= part.top && local.y <= part.top + part.height) {
        return (index, LayoutCompositePartHandle.move);
      }
    }
    return null;
  }

  static LayoutPoint _toNodeLocal(LayoutPoint point, LayoutNode node) =>
      _rotatePointer(point, node.geometry, -node.transform.rotationDegrees,
          pivotX: node.transform.pivotX, pivotY: node.transform.pivotY);

  static LayoutPoint _rotatePointer(
    LayoutPoint point,
    LayoutRect rect,
    double degrees, {
    double pivotX = 0.5,
    double pivotY = 0.5,
  }) {
    final pivot = LayoutPoint(
      rect.left + rect.width * pivotX,
      rect.top + rect.height * pivotY,
    );
    final radians = degrees * math.pi / 180;
    final dx = point.x - pivot.x;
    final dy = point.y - pivot.y;
    return LayoutPoint(
      pivot.x + dx * math.cos(radians) - dy * math.sin(radians),
      pivot.y + dx * math.sin(radians) + dy * math.cos(radians),
    );
  }

  void _clear() {
    _gesture = null;
    _nodeGeometry = null;
    _nodeRotation = 0;
    _pivotX = 0.5;
    _pivotY = 0.5;
  }
}

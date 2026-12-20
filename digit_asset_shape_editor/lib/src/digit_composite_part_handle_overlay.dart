import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:alhambra_layout_shape/layout_asset_shape.dart';
import 'package:flutter/material.dart';

/// Non-interactive handle overlay to stack above [LayoutEditorCanvas].
///
/// Pointer routing remains in the shared canvas through
/// [LayoutCompositePartCanvasInteraction]; this widget only paints feedback.
class LayoutCompositePartHandleOverlay extends StatelessWidget {
  const LayoutCompositePartHandleOverlay({
    required this.definition,
    required this.selectedPartIndex,
    required this.nodeGeometry,
    required this.viewportScale,
    required this.viewportTranslation,
    this.nodeRotationDegrees = 0,
    this.pivotX = 0.5,
    this.pivotY = 0.5,
    this.color = const Color(0xFF2563EB),
    this.rotationHandleOffset = 0.075,
    super.key,
  });

  final LayoutCompositeShapeDefinition definition;
  final int selectedPartIndex;
  final LayoutRect nodeGeometry;
  final double viewportScale;
  final Offset viewportTranslation;
  final double nodeRotationDegrees;
  final double pivotX;
  final double pivotY;
  final Color color;
  final double rotationHandleOffset;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _CompositePartHandlePainter(
        definition: definition,
        selectedPartIndex: selectedPartIndex,
        nodeGeometry: nodeGeometry,
        viewportScale: viewportScale,
        viewportTranslation: viewportTranslation,
        nodeRotationDegrees: nodeRotationDegrees,
        pivotX: pivotX,
        pivotY: pivotY,
        color: color,
        rotationHandleOffset: rotationHandleOffset,
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class _CompositePartHandlePainter extends CustomPainter {
  const _CompositePartHandlePainter({
    required this.definition,
    required this.selectedPartIndex,
    required this.nodeGeometry,
    required this.viewportScale,
    required this.viewportTranslation,
    required this.nodeRotationDegrees,
    required this.pivotX,
    required this.pivotY,
    required this.color,
    required this.rotationHandleOffset,
  });

  final LayoutCompositeShapeDefinition definition;
  final int selectedPartIndex;
  final LayoutRect nodeGeometry;
  final double viewportScale;
  final Offset viewportTranslation;
  final double nodeRotationDegrees;
  final double pivotX;
  final double pivotY;
  final Color color;
  final double rotationHandleOffset;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectedPartIndex < 0 ||
        selectedPartIndex >= definition.parts.length ||
        !viewportScale.isFinite || viewportScale <= 0) return;
    final part = definition.parts[selectedPartIndex];
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final handle = Paint()..color = color;
    final points = <Offset>[
      _map(part.left, part.top, part),
      _map(part.left + part.width, part.top, part),
      _map(part.left + part.width, part.top + part.height, part),
      _map(part.left, part.top + part.height, part),
    ];
    final path = ui.Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.close();
    canvas.drawPath(path, outline);
    for (final point in points) {
      canvas.drawCircle(point, 6, handle);
      canvas.drawCircle(point, 3, Paint()..color = Colors.white);
    }
    final center = _map(
      part.left + part.width / 2,
      part.top - rotationHandleOffset,
      part,
    );
    canvas.drawLine(points[0], center, outline);
    canvas.drawCircle(center, 7, handle);
    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  Offset _map(double x, double y, LayoutShapePart part) {
    final partCenterX = part.left + part.width / 2;
    final partCenterY = part.top + part.height / 2;
    final partRadians = part.rotationDegrees * math.pi / 180;
    final partDx = x - partCenterX;
    final partDy = y - partCenterY;
    final partX = partCenterX + partDx * math.cos(partRadians) -
        partDy * math.sin(partRadians);
    final partY = partCenterY + partDx * math.sin(partRadians) +
        partDy * math.cos(partRadians);
    final worldX = nodeGeometry.left + partX * nodeGeometry.width;
    final worldY = nodeGeometry.top + partY * nodeGeometry.height;
    final pivotXWorld = nodeGeometry.left + nodeGeometry.width * pivotX;
    final pivotYWorld = nodeGeometry.top + nodeGeometry.height * pivotY;
    final nodeRadians = nodeRotationDegrees * math.pi / 180;
    final dx = worldX - pivotXWorld;
    final dy = worldY - pivotYWorld;
    final rotatedX = pivotXWorld + dx * math.cos(nodeRadians) -
        dy * math.sin(nodeRadians);
    final rotatedY = pivotYWorld + dx * math.sin(nodeRadians) +
        dy * math.cos(nodeRadians);
    return Offset(
      viewportTranslation.dx + rotatedX * viewportScale,
      viewportTranslation.dy + rotatedY * viewportScale,
    );
  }

  @override
  bool shouldRepaint(covariant _CompositePartHandlePainter oldDelegate) =>
      oldDelegate.definition != definition ||
      oldDelegate.selectedPartIndex != selectedPartIndex ||
      oldDelegate.nodeGeometry != nodeGeometry ||
      oldDelegate.viewportScale != viewportScale ||
      oldDelegate.viewportTranslation != viewportTranslation ||
      oldDelegate.nodeRotationDegrees != nodeRotationDegrees ||
      oldDelegate.pivotX != pivotX ||
      oldDelegate.pivotY != pivotY ||
      oldDelegate.color != color ||
      oldDelegate.rotationHandleOffset != rotationHandleOffset;
}

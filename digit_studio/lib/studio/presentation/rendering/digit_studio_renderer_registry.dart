import 'dart:math' as math;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';

import '../../domain/domain_preset.dart';
import '../theme/element_visuals.dart';

/// Builds the Studio presentation adapter for the shared editor's renderer
/// registry. The shared editor remains unaware of Studio domains and Flutter
/// domain catalogs.
abstract final class DigitStudioRendererRegistry {
  /// Creates one renderer per asset kind declared by [preset].
  ///
  /// Unknown kinds are intentionally not registered; the shared editor's
  /// generic fallback renderer remains available for forward compatibility.
  /// Runtime status is deliberately not painted here because it belongs to
  /// the operation/runtime projection, not the design-time document.
  static LayoutComponentRegistry forPreset(
    DomainPreset preset, {
    Map<String, Color> colorOverrides = const {},
    bool showLabels = true,
  }) {
    final renderers = preset.elementTypes.map((definition) {
      final color =
          colorOverrides[definition.id] ?? ElementVisuals.colorFor(definition.id);
      return LayoutComponentRenderer(
        kind: definition.id,
        paint: (canvas, bounds, node, selected, scale) {
          _paintAsset(
            canvas: canvas,
            bounds: bounds,
            node: node,
            selected: selected,
            scale: scale,
            shape: definition.shape,
            color: color,
            showLabel: showLabels,
          );
        },
      );
    });
    return LayoutComponentRegistry(renderers);
  }

  static void _paintAsset({
    required Canvas canvas,
    required Rect bounds,
    required LayoutNode node,
    required bool selected,
    required double scale,
    required ElementShape shape,
    required Color color,
    required bool showLabel,
  }) {
    final safeScale = math.max(scale, 0.001).toDouble();
    final fill = Paint()
      ..color = color.withOpacity(selected ? 0.42 : 0.24)
      ..isAntiAlias = true;
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (selected ? 2 : 1) / safeScale
      ..isAntiAlias = true;

    if (shape == ElementShape.circle) {
      canvas.drawOval(bounds, fill);
      canvas.drawOval(bounds, outline);
    } else {
      final radius = Radius.circular(
        math.min(4 / safeScale, bounds.shortestSide / 5).toDouble(),
      );
      final rect = RRect.fromRectAndRadius(bounds, radius);
      canvas.drawRRect(rect, fill);
      canvas.drawRRect(rect, outline);
    }

    final label = node.name?.trim() ?? '';
    if (!showLabel ||
        label.isEmpty ||
        bounds.width < 16 / safeScale ||
        bounds.height < 12 / safeScale) {
      return;
    }

    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: const Color(0xFF1E293B),
          fontSize: 11 / safeScale,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(
        maxWidth: math.max(0, bounds.width - 8 / safeScale).toDouble(),
      );
    text.paint(
      canvas,
      Offset(
        bounds.center.dx - text.width / 2,
        bounds.center.dy - text.height / 2,
      ),
    );
  }
}

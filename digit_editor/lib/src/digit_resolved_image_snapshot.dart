import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

import 'layout_component_registry.dart';

/// Exact-version decoded images for one synchronous paint pass.
///
/// The host owns these ui.Image instances and controls their disposal.
final class LayoutResolvedImageSnapshot {
  LayoutResolvedImageSnapshot(Map<LayoutAssetVersionRef, ui.Image> images)
      : _images = Map.unmodifiable({
          for (final entry in images.entries)
            _key(entry.key.validated()): entry.value,
        });

  final Map<String, ui.Image> _images;
  ui.Image? imageFor(LayoutAssetVersionRef reference) =>
      _images[_key(reference.validated())];
  int get length => _images.length;

  static String _key(LayoutAssetVersionRef ref) =>
      '${ref.assetId.length}:${ref.assetId}:${ref.version}';
}

/// Renderer for extension kind layout.image. The placement JSON is stored in
/// node.properties['layoutImage']; missing/invalid assets show a placeholder.
abstract final class LayoutImageNodeRenderer {
  static const kind = 'layout.image';
  static const propertyKey = 'layoutImage';

  static LayoutComponentRenderer create({
    required LayoutResolvedImageSnapshot snapshot,
    Color placeholderColor = const Color(0xFFE2E8F0),
    Color borderColor = const Color(0xFF94A3B8),
  }) =>
      LayoutComponentRenderer(
        kind: kind,
        paint: (canvas, bounds, node, selected, scale) {
          LayoutImagePlacement? placement;
          try {
            final raw = node.properties[propertyKey];
            if (raw is Map) {
              placement = LayoutImagePlacement.fromJson(
                raw.cast<String, Object?>(),
              );
            }
          } on Object {
            placement = null;
          }
          final image =
              placement == null ? null : snapshot.imageFor(placement.asset);
          if (placement == null || image == null) {
            _placeholder(canvas, bounds, selected, scale,
                placeholderColor, borderColor);
            return;
          }
          paintPlacement(canvas, bounds, image, placement);
          if (selected) {
            canvas.drawRect(
              bounds,
              Paint()
                ..color = const Color(0xFF2563EB)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2 / scale,
            );
          }
        },
      );

  static void paintPlacement(
    Canvas canvas,
    Rect bounds,
    ui.Image image,
    LayoutImagePlacement placement,
  ) {
    placement.validated();
    final crop = placement.crop;
    final source = Rect.fromLTWH(
      image.width * crop.left,
      image.height * crop.top,
      image.width * crop.width,
      image.height * crop.height,
    );
    final fit = switch (placement.fit) {
      LayoutImageFit.contain => BoxFit.contain,
      LayoutImageFit.cover => BoxFit.cover,
      LayoutImageFit.fill => BoxFit.fill,
    };
    final fitted = applyBoxFit(
      fit, Size(source.width, source.height), bounds.size,
    );
    final sourceRect = Alignment.center.inscribe(fitted.source, source);
    final destination = Alignment.center.inscribe(fitted.destination, bounds);
    final center = bounds.center;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(placement.rotationDegrees * math.pi / 180);
    canvas.scale(
      placement.flipHorizontal ? -1 : 1,
      placement.flipVertical ? -1 : 1,
    );
    canvas.translate(-center.dx, -center.dy);
    canvas.drawImageRect(
      image,
      sourceRect,
      destination,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, placement.opacity),
    );
    canvas.restore();
  }

  static void _placeholder(
    Canvas canvas, Rect bounds, bool selected, double scale,
    Color fill, Color border,
  ) {
    canvas.drawRect(bounds, Paint()..color = fill);
    canvas.drawRect(
      bounds,
      Paint()
        ..color = selected ? const Color(0xFF2563EB) : border
        ..style = PaintingStyle.stroke
        ..strokeWidth = (selected ? 2 : 1) / scale,
    );
    final iconSize = (bounds.shortestSide * 0.28).clamp(8.0, 28.0).toDouble();
    final icon = Rect.fromCenter(
      center: bounds.center, width: iconSize, height: iconSize * 0.72,
    );
    final paint = Paint()
      ..color = const Color(0xFF64748B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / scale;
    canvas.drawRRect(
      RRect.fromRectAndRadius(icon, Radius.circular(2 / scale)), paint,
    );
    canvas.drawCircle(
      Offset(icon.left + icon.width * 0.28, icon.top + icon.height * 0.28),
      iconSize * 0.07,
      Paint()..color = paint.color,
    );
    final path = Path()
      ..moveTo(icon.left + icon.width * 0.12, icon.bottom - icon.height * 0.15)
      ..lineTo(icon.left + icon.width * 0.42, icon.top + icon.height * 0.48)
      ..lineTo(icon.left + icon.width * 0.58, icon.top + icon.height * 0.62)
      ..lineTo(icon.left + icon.width * 0.78, icon.top + icon.height * 0.35)
      ..lineTo(icon.right - icon.width * 0.08, icon.bottom - icon.height * 0.15);
    canvas.drawPath(path, paint);
  }
}

/// Paints a background before nodes. No I/O or image decoding occurs here.
abstract final class LayoutCanvasBackgroundPainter {
  static void paint(
    Canvas canvas, Rect bounds, LayoutCanvasBackground background,
    LayoutResolvedImageSnapshot snapshot,
  ) {
    background.validated();
    switch (background.kind) {
      case LayoutBackgroundKind.solid:
        canvas.drawRect(bounds, Paint()..color = Color(background.colorArgb!));
      case LayoutBackgroundKind.linearGradient:
        final angle = background.gradientAngleDegrees * math.pi / 180;
        final radius = bounds.longestSide / 2;
        final delta = Offset(radius * math.cos(angle), radius * math.sin(angle));
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = ui.Gradient.linear(
              bounds.center - delta,
              bounds.center + delta,
              background.gradientStops.map((s) => Color(s.colorArgb)).toList(),
              background.gradientStops.map((s) => s.position).toList(),
            ),
        );
      case LayoutBackgroundKind.pattern:
        canvas.drawRect(bounds, Paint()..color = const Color(0xFFF8FAFC));
        final paint = Paint()
          ..color = Color(background.patternColorArgb)
          ..strokeWidth = 1;
        final step = background.patternSpacing;
        if (background.pattern == LayoutBackgroundPattern.diagonal) {
          for (var x = bounds.left - bounds.height;
              x < bounds.right; x += step) {
            canvas.drawLine(Offset(x, bounds.top),
                Offset(x + bounds.height, bounds.bottom), paint);
          }
        } else if (background.pattern == LayoutBackgroundPattern.dots) {
          for (var x = bounds.left; x <= bounds.right; x += step) {
            for (var y = bounds.top; y <= bounds.bottom; y += step) {
              canvas.drawCircle(Offset(x, y), 1.5, paint);
            }
          }
        } else {
          for (var x = bounds.left; x <= bounds.right; x += step) {
            canvas.drawLine(Offset(x, bounds.top), Offset(x, bounds.bottom), paint);
          }
          for (var y = bounds.top; y <= bounds.bottom; y += step) {
            canvas.drawLine(Offset(bounds.left, y), Offset(bounds.right, y), paint);
          }
        }
      case LayoutBackgroundKind.image:
        final ref = background.imageAsset!;
        final image = snapshot.imageFor(ref);
        if (image == null) {
          canvas.drawRect(bounds, Paint()..color = const Color(0xFFE2E8F0));
        } else {
          LayoutImageNodeRenderer.paintPlacement(
            canvas,
            bounds,
            image,
            LayoutImagePlacement(
              asset: ref,
              fit: background.imageFit,
              crop: background.imageCrop,
              opacity: background.imageOpacity,
              includeInExport: background.includeInExport,
            ),
          );
        }
    }
  }
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:alhambra_layout_core/layout_core.dart'
    show LayoutNode, LayoutRect, LayoutMetadataAssetReference;
import 'package:alhambra_layout_editor/layout_editor.dart';
import 'package:alhambra_layout_asset_shape/layout_asset_shape.dart';
import 'package:flutter/material.dart';

import 'layout_shape_inspector.dart';

const layoutShapeAssetNodeKind = 'alhambra.shape.asset';
const layoutShapeAssetIdProperty = 'shapeAssetId';
const layoutShapeAssetVersionProperty = 'shapeVersion';

final class LayoutShapePaletteItem {
  const LayoutShapePaletteItem({
    required this.reference,
    required this.displayName,
    required this.description,
  });

  final LayoutMetadataAssetReference reference;
  final String displayName;
  final String? description;

  LayoutNode createNode({
    required String nodeId,
    required LayoutRect geometry,
    String? name,
  }) {
    reference.validate();
    return LayoutNode(
      id: nodeId,
      kind: layoutShapeAssetNodeKind,
      kindVersion: 1,
      name: name ?? displayName,
      geometry: geometry.validated(),
      properties: {
        layoutShapeAssetIdProperty: reference.assetId,
        layoutShapeAssetVersionProperty: reference.version,
      },
    );
  }
}

/// Adds palette entries and a renderer to one shared editor instance.
final class LayoutShapeEditorExtension {
  LayoutShapeEditorExtension({
    required this.catalog,
    this.fillColor = const Color(0xFFE2E8F0),
    this.strokeColor = const Color(0xFF334155),
    this.strokeWidth = 1.5,
  }) {
    catalog.validate();
    if (!strokeWidth.isFinite || strokeWidth <= 0) {
      throw ArgumentError.value(strokeWidth, 'strokeWidth');
    }
    _shapes = {
      for (final shape in catalog.shapes) _shapeKey(shape.reference): shape,
    };
  }

  final LayoutShapeCatalogSnapshot catalog;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;
  late final Map<String, LayoutShapeAssetDefinition> _shapes;

  List<LayoutShapePaletteItem> get paletteItems => List.unmodifiable([
    for (final shape in catalog.shapes)
      LayoutShapePaletteItem(
        reference: shape.reference,
        displayName: shape.displayName,
        description: switch (shape) {
          LayoutPathShapeAsset(:final definition) => definition.description,
          LayoutCompositeShapeAsset(:final definition) => definition.description,
        },
      ),
  ]);

  LayoutComponentRegistry createRegistry({
    Iterable<LayoutComponentRenderer> additionalRenderers = const [],
  }) => LayoutComponentRegistry([
    ...additionalRenderers,
    LayoutComponentRenderer(kind: layoutShapeAssetNodeKind, paint: _paintNode),
  ]);

  void _paintNode(
    ui.Canvas canvas,
    ui.Rect bounds,
    LayoutNode node,
    bool selected,
    double scale,
  ) {
    final properties = node.properties;
    final assetId = properties[layoutShapeAssetIdProperty];
    final version = properties[layoutShapeAssetVersionProperty];
    if (assetId is! String || assetId.trim().isEmpty ||
        version is! int || version < 1) {
      _paintInvalidNode(canvas, bounds, scale);
      return;
    }
    final shape = _shapes['$assetId@$version'];
    if (shape == null) {
      _paintInvalidNode(canvas, bounds, scale);
      return;
    }

    final nodeFill = _readColor(properties[layoutShapeFillColorProperty], fillColor);
    final nodeStroke = _readColor(properties[layoutShapeStrokeColorProperty], strokeColor);
    final nodeStrokeWidth = _readPositiveWidth(properties[layoutShapeStrokeWidthProperty], strokeWidth);
    final rotation = _readRotation(properties[layoutShapeRotationProperty]);
    final fill = ui.Paint()
      ..color = nodeFill
      ..style = ui.PaintingStyle.fill
      ..isAntiAlias = true;
    final stroke = ui.Paint()
      ..color = nodeStroke
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = nodeStrokeWidth / (scale > 0 ? scale : 1)
      ..isAntiAlias = true;
    ui.Offset mapPoint(ui.Offset point) => ui.Offset(
      bounds.left + point.dx * bounds.width,
      bounds.top + point.dy * bounds.height,
    );

    final path = ui.Path();
    _appendShape(path, shape, mapPoint, 1);
    if (rotation != 0) {
      canvas.save();
      canvas.translate(bounds.center.dx, bounds.center.dy);
      canvas.rotate(rotation * math.pi / 180);
      canvas.translate(-bounds.center.dx, -bounds.center.dy);
    }
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    if (rotation != 0) canvas.restore();
  }

  void _appendShape(
    ui.Path output,
    LayoutShapeAssetDefinition shape,
    ui.Offset Function(ui.Offset) transform,
    int depth,
  ) {
    if (depth > catalog.limits.maxDependencyDepth) {
      throw StateError('Shape renderer exceeded validated dependency depth.');
    }
    switch (shape) {
      case LayoutPathShapeAsset(:final definition):
        for (final command in definition.commands) {
          switch (command.operation) {
            case LayoutPathOperation.moveTo:
              final p = transform(ui.Offset(command.x1!, command.y1!));
              output.moveTo(p.dx, p.dy);
            case LayoutPathOperation.lineTo:
              final p = transform(ui.Offset(command.x1!, command.y1!));
              output.lineTo(p.dx, p.dy);
            case LayoutPathOperation.quadraticTo:
              final c = transform(ui.Offset(command.x1!, command.y1!));
              final p = transform(ui.Offset(command.x2!, command.y2!));
              output.quadraticBezierTo(c.dx, c.dy, p.dx, p.dy);
            case LayoutPathOperation.cubicTo:
              final c1 = transform(ui.Offset(command.x1!, command.y1!));
              final c2 = transform(ui.Offset(command.x2!, command.y2!));
              final p = transform(ui.Offset(command.x3!, command.y3!));
              output.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p.dx, p.dy);
            case LayoutPathOperation.close:
              output.close();
          }
        }
      case LayoutCompositeShapeAsset(:final definition):
        for (final part in definition.parts) {
          final child = _shapes[_shapeKey(part.shape)];
          if (child == null) {
            throw StateError('Validated catalog lost shape ${_shapeKey(part.shape)}.');
          }
          final radians = part.rotationDegrees * math.pi / 180;
          final cosine = math.cos(radians);
          final sine = math.sin(radians);
          final cx = part.left + part.width / 2;
          final cy = part.top + part.height / 2;
          ui.Offset partTransform(ui.Offset point) {
            final x = part.left + point.dx * part.width;
            final y = part.top + point.dy * part.height;
            final dx = x - cx;
            final dy = y - cy;
            return transform(ui.Offset(
              cx + dx * cosine - dy * sine,
              cy + dx * sine + dy * cosine,
            ));
          }
          _appendShape(output, child, partTransform, depth + 1);
        }
    }
  }

  void _paintInvalidNode(ui.Canvas canvas, ui.Rect bounds, double scale) {
    final paint = ui.Paint()
      ..color = const Color(0xFFB91C1C)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.5 / (scale > 0 ? scale : 1);
    canvas.drawRect(bounds, paint);
    canvas.drawLine(bounds.topLeft, bounds.bottomRight, paint);
    canvas.drawLine(bounds.topRight, bounds.bottomLeft, paint);
  }
}

String _shapeKey(LayoutMetadataAssetReference reference) =>
    '${reference.assetId}@${reference.version}';


Color _readColor(Object? value, Color fallback) {
  if (value is! String) return fallback;
  final raw = value.replaceFirst('#', '');
  final parsed = int.tryParse(raw, radix: 16);
  if (parsed == null || (raw.length != 6 && raw.length != 8)) return fallback;
  return Color(raw.length == 6 ? 0xFF000000 | parsed : parsed);
}

double _readPositiveWidth(Object? value, double fallback) =>
    value is num && value.isFinite && value > 0
        ? value.toDouble().clamp(0.1, 32).toDouble()
        : fallback;

double _readRotation(Object? value) =>
    value is num && value.isFinite
        ? value.toDouble().clamp(-180, 180).toDouble()
        : 0;

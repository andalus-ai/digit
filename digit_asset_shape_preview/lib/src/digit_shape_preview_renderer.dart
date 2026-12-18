import 'dart:math' as math;
import 'dart:typed_data';

import 'package:alhambra_layout_asset_shape/layout_asset_shape.dart';
import 'package:alhambra_layout_core/layout_core.dart';
import 'package:image/image.dart' as img;

/// Renders the existing normalized shape contracts into a PNG preview.
/// Rendering is deterministic and independent of Flutter widgets/canvases.
final class LayoutShapePreviewRenderer {
  const LayoutShapePreviewRenderer({
    this.background = const [255, 255, 255],
    this.stroke = const [38, 48, 61],
    this.padding = 24,
    this.strokeWidth = 3,
    this.curveSegments = 16,
  });

  final List<int> background;
  final List<int> stroke;
  final int padding;
  final int strokeWidth;
  final int curveSegments;

  Uint8List render({
    required LayoutShapeAssetDefinition shape,
    required LayoutShapeCatalogSnapshot catalog,
    int size = 512,
  }) {
    catalog.validate();
    if (size <= 0 || padding < 0 || padding * 2 >= size ||
        size > 4096 || strokeWidth <= 0 || curveSegments < 2 || curveSegments > 64 ||
        background.length != 3 || stroke.length != 3 ||
        [...background, ...stroke].any((value) => value < 0 || value > 255)) {
      throw ArgumentError('Invalid shape preview render settings.');
    }

    final byReference = <String, LayoutShapeAssetDefinition>{
      for (final item in catalog.shapes) _shapeKey(item.reference): item,
    };
    var totalSegments = 0;
    var visitedParts = 0;
    const maxSegments = 100000;
    const maxVisitedParts = 10000;
    final canvas = img.Image(width: size, height: size);
    img.fill(canvas, color: img.ColorRgb8(background[0], background[1], background[2]));
    final color = img.ColorRgb8(stroke[0], stroke[1], stroke[2]);
    final drawable = size - padding * 2;
    final scalePoint = (_PreviewPoint point) => _PreviewPoint(
      padding + point.x * drawable,
      padding + point.y * drawable,
    );

    void paintDefinition(
      LayoutShapeAssetDefinition definition,
      _PreviewPoint Function(_PreviewPoint) transform,
      int depth,
    ) {
      if (depth > 32) throw ArgumentError('Shape preview dependency depth exceeded.');
      switch (definition) {
        case LayoutPathShapeAsset(definition: final pathDefinition):
          final segments = _flatten(
            pathDefinition.commands,
            maxSegments: maxSegments - totalSegments,
          );
          totalSegments += segments.length;
          if (totalSegments > maxSegments) {
            throw ArgumentError('Shape preview segment budget exceeded.');
          }
          for (final segment in segments) {
            final start = scalePoint(transform(segment.$1));
            final end = scalePoint(transform(segment.$2));
            img.drawLine(
              canvas,
              x1: start.x.round(),
              y1: start.y.round(),
              x2: end.x.round(),
              y2: end.y.round(),
              color: color,
              antialias: true,
              thickness: strokeWidth,
            );
          }
        case LayoutCompositeShapeAsset(definition: final compositeDefinition):
          for (final part in compositeDefinition.parts) {
            visitedParts++;
            if (visitedParts > maxVisitedParts) {
              throw ArgumentError('Shape preview composite-part budget exceeded.');
            }
            final childKey = _shapeKey(part.shape);
            final child = byReference[childKey];
            if (child == null) {
              throw ArgumentError('Shape preview cannot resolve $childKey.');
            }
            final radians = part.rotationDegrees * math.pi / 180;
            final cosAngle = math.cos(radians);
            final sinAngle = math.sin(radians);
            final centerX = part.left + part.width / 2;
            final centerY = part.top + part.height / 2;
            _PreviewPoint partTransform(_PreviewPoint point) {
              final x = part.left + point.x * part.width;
              final y = part.top + point.y * part.height;
              final dx = x - centerX;
              final dy = y - centerY;
              return transform(_PreviewPoint(
                centerX + dx * cosAngle - dy * sinAngle,
                centerY + dx * sinAngle + dy * cosAngle,
              ));
            }
            paintDefinition(child, partTransform, depth + 1);
          }
      }
    }

    paintDefinition(shape, (point) => point, 1);
    return Uint8List.fromList(img.encodePng(canvas));
  }

  List<(_PreviewPoint, _PreviewPoint)> _flatten(
    List<LayoutPathCommand> commands, {
    required int maxSegments,
  }) {
    final segments = <(_PreviewPoint, _PreviewPoint)>[];
    void addSegment(_PreviewPoint start, _PreviewPoint end) {
      if (segments.length >= maxSegments) {
        throw ArgumentError('Shape preview segment budget exceeded.');
      }
      segments.add((start, end));
    }
    _PreviewPoint? current;
    _PreviewPoint? subpathStart;
    for (final command in commands) {
      switch (command.operation) {
        case LayoutPathOperation.moveTo:
          current = _PreviewPoint(command.x1!, command.y1!);
          subpathStart = current;
        case LayoutPathOperation.lineTo:
          final next = _PreviewPoint(command.x1!, command.y1!);
          if (current != null) addSegment(current, next);
          current = next;
        case LayoutPathOperation.quadraticTo:
          final start = current;
          final control = _PreviewPoint(command.x1!, command.y1!);
          final end = _PreviewPoint(command.x2!, command.y2!);
          if (start != null) {
            var previous = start;
            for (var step = 1; step <= curveSegments; step++) {
              final t = step / curveSegments;
              final inverse = 1 - t;
              final point = _PreviewPoint(
                inverse * inverse * start.x + 2 * inverse * t * control.x + t * t * end.x,
                inverse * inverse * start.y + 2 * inverse * t * control.y + t * t * end.y,
              );
              addSegment(previous, point);
              previous = point;
            }
          }
          current = end;
        case LayoutPathOperation.cubicTo:
          final start = current;
          final control1 = _PreviewPoint(command.x1!, command.y1!);
          final control2 = _PreviewPoint(command.x2!, command.y2!);
          final end = _PreviewPoint(command.x3!, command.y3!);
          if (start != null) {
            var previous = start;
            for (var step = 1; step <= curveSegments; step++) {
              final t = step / curveSegments;
              final inverse = 1 - t;
              final point = _PreviewPoint(
                inverse * inverse * inverse * start.x +
                    3 * inverse * inverse * t * control1.x +
                    3 * inverse * t * t * control2.x + t * t * t * end.x,
                inverse * inverse * inverse * start.y +
                    3 * inverse * inverse * t * control1.y +
                    3 * inverse * t * t * control2.y + t * t * t * end.y,
              );
              addSegment(previous, point);
              previous = point;
            }
          }
          current = end;
        case LayoutPathOperation.close:
          if (current != null && subpathStart != null) {
            addSegment(current, subpathStart);
            current = subpathStart;
          }
      }
    }
    return segments;
  }
}

final class _PreviewPoint {
  const _PreviewPoint(this.x, this.y);
  final double x;
  final double y;
}

String _shapeKey(LayoutAssetReference reference) =>
    '${reference.assetId}@${reference.version}';

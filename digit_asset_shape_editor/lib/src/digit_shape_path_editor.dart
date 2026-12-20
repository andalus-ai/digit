import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

import 'layout_shape_path_editing.dart';

/// A pointer-driven normalized vector path editor.
///
/// The host owns document history and persistence. [onChanged] receives
/// transient immutable drafts during a drag; [onChangeEnd] fires once when the
/// gesture completes so the host can create one history entry.
class LayoutShapePathEditor extends StatefulWidget {
  const LayoutShapePathEditor({
    required this.definition,
    required this.onChanged,
    required this.onChangeEnd,
    this.onSelectedPointChanged,
    this.selectedPoint,
    this.gridDivisions = 0,
    this.backgroundColor = const Color(0xFFF8FAFC),
    this.pathColor = const Color(0xFF334155),
    this.fillColor = const Color(0xFFE2E8F0),
    this.handleColor = const Color(0xFF2563EB),
    this.selectedHandleColor = const Color(0xFFEA580C),
    this.handleRadius = 6,
    super.key,
  }) : assert(gridDivisions >= 0),
       assert(handleRadius > 0);

  final LayoutShapeDefinition definition;
  final ValueChanged<LayoutShapeDefinition> onChanged;
  final ValueChanged<LayoutShapeDefinition> onChangeEnd;
  final ValueChanged<LayoutShapePointRef?>? onSelectedPointChanged;
  final LayoutShapePointRef? selectedPoint;
  /// Zero disables grid snapping; otherwise snap to this many divisions.
  final int gridDivisions;
  final Color backgroundColor;
  final Color pathColor;
  final Color fillColor;
  final Color handleColor;
  final Color selectedHandleColor;
  final double handleRadius;

  @override
  State<LayoutShapePathEditor> createState() => _LayoutShapePathEditorState();
}

/// Stable selection address within a shape definition.
@immutable
class LayoutShapePointRef {
  const LayoutShapePointRef({required this.commandIndex, required this.kind});
  final int commandIndex;
  final LayoutShapePointKind kind;

  @override
  bool operator ==(Object other) =>
      other is LayoutShapePointRef &&
      other.commandIndex == commandIndex &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(commandIndex, kind);
}

class _PathPoint {
  const _PathPoint(this.ref, this.position);
  final LayoutShapePointRef ref;
  final Offset position;
}

class _LayoutShapePathEditorState extends State<LayoutShapePathEditor> {
  LayoutShapePointRef? _activePoint;
  LayoutShapeDefinition? _draft;

  LayoutShapeDefinition get _current => _draft ?? widget.definition;

  @override
  void didUpdateWidget(covariant LayoutShapePathEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.definition, widget.definition)) {
      final acceptedDraft = identical(widget.definition, _draft);
      _draft = null;
      if (!acceptedDraft) _activePoint = null;
    }
  }

  List<_PathPoint> _points(LayoutShapeDefinition definition) {
    final result = <_PathPoint>[];
    for (var i = 0; i < definition.commands.length; i++) {
      final command = definition.commands[i];
      switch (command.operation) {
        case LayoutPathOperation.moveTo:
        case LayoutPathOperation.lineTo:
          result.add(_PathPoint(
            LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor),
            Offset(command.x1!, command.y1!),
          ));
        case LayoutPathOperation.quadraticTo:
          result
            ..add(_PathPoint(
              LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control1),
              Offset(command.x1!, command.y1!),
            ))
            ..add(_PathPoint(
              LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor),
              Offset(command.x2!, command.y2!),
            ));
        case LayoutPathOperation.cubicTo:
          result
            ..add(_PathPoint(
              LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control1),
              Offset(command.x1!, command.y1!),
            ))
            ..add(_PathPoint(
              LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control2),
              Offset(command.x2!, command.y2!),
            ))
            ..add(_PathPoint(
              LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor),
              Offset(command.x3!, command.y3!),
            ));
        case LayoutPathOperation.close:
          break;
      }
    }
    return result;
  }

  Offset _toScreen(Offset point, Size size) =>
      Offset(point.dx * size.width, point.dy * size.height);

  Offset _toNormalized(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0.0, 1.0),
    (point.dy / size.height).clamp(0.0, 1.0),
  );

  void _start(DragStartDetails details, Size size) {
    final points = _points(_current);
    _PathPoint? nearest;
    var nearestDistance = double.infinity;
    for (final point in points) {
      final distance = (_toScreen(point.position, size) - details.localPosition).distance;
      if (distance < nearestDistance) {
        nearest = point;
        nearestDistance = distance;
      }
    }
    final hitRadius = math.max(18.0, widget.handleRadius * 2.5);
    if (nearest == null || nearestDistance > hitRadius) {
      setState(() => _activePoint = null);
      widget.onSelectedPointChanged?.call(null);
      return;
    }
    setState(() => _activePoint = nearest!.ref);
    widget.onSelectedPointChanged?.call(nearest.ref);
  }

  void _update(DragUpdateDetails details, Size size) {
    final active = _activePoint;
    if (active == null || size.isEmpty) return;
    var normalized = _toNormalized(details.localPosition, size);
    final divisions = widget.gridDivisions;
    if (divisions > 0) {
      normalized = Offset(
        (normalized.dx * divisions).round() / divisions,
        (normalized.dy * divisions).round() / divisions,
      );
    }
    final next = LayoutShapePathEditing.movePoint(
      _current,
      commandIndex: active.commandIndex,
      point: active.kind,
      x: normalized.dx,
      y: normalized.dy,
    );
    setState(() => _draft = next);
    widget.onChanged(next);
  }

  void _end(DragEndDetails details) {
    final draft = _draft;
    if (draft != null) widget.onChangeEnd(draft);
  }

  void _cancel() {
    setState(() {
      _draft = null;
      _activePoint = null;
    });
    widget.onSelectedPointChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) => _start(details, size),
        onPanUpdate: (details) => _update(details, size),
        onPanEnd: _end,
        onPanCancel: _cancel,
        child: CustomPaint(
          size: size,
          painter: _ShapePathPainter(
            definition: _current,
            selectedPoint: widget.selectedPoint ?? _activePoint,
            backgroundColor: widget.backgroundColor,
            pathColor: widget.pathColor,
            fillColor: widget.fillColor,
            handleColor: widget.handleColor,
            selectedHandleColor: widget.selectedHandleColor,
            handleRadius: widget.handleRadius,
          ),
        ),
      );
    },
  );
}

class _ShapePathPainter extends CustomPainter {
  const _ShapePathPainter({
    required this.definition,
    required this.selectedPoint,
    required this.backgroundColor,
    required this.pathColor,
    required this.fillColor,
    required this.handleColor,
    required this.selectedHandleColor,
    required this.handleRadius,
  });

  final LayoutShapeDefinition definition;
  final LayoutShapePointRef? selectedPoint;
  final Color backgroundColor;
  final Color pathColor;
  final Color fillColor;
  final Color handleColor;
  final Color selectedHandleColor;
  final double handleRadius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = backgroundColor);
    final path = ui.Path();
    Offset map(double x, double y) => Offset(x * size.width, y * size.height);
    for (final command in definition.commands) {
      switch (command.operation) {
        case LayoutPathOperation.moveTo:
          final p = map(command.x1!, command.y1!);
          path.moveTo(p.dx, p.dy);
        case LayoutPathOperation.lineTo:
          final p = map(command.x1!, command.y1!);
          path.lineTo(p.dx, p.dy);
        case LayoutPathOperation.quadraticTo:
          final c = map(command.x1!, command.y1!);
          final p = map(command.x2!, command.y2!);
          path.quadraticBezierTo(c.dx, c.dy, p.dx, p.dy);
        case LayoutPathOperation.cubicTo:
          final c1 = map(command.x1!, command.y1!);
          final c2 = map(command.x2!, command.y2!);
          final p = map(command.x3!, command.y3!);
          path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p.dx, p.dy);
        case LayoutPathOperation.close:
          path.close();
      }
    }
    canvas.drawPath(path, Paint()..color = fillColor..style = PaintingStyle.fill);
    canvas.drawPath(path, Paint()
      ..color = pathColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round);

    for (var i = 0; i < definition.commands.length; i++) {
      final command = definition.commands[i];
      final handles = switch (command.operation) {
        LayoutPathOperation.moveTo || LayoutPathOperation.lineTo => [
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor), Offset(command.x1!, command.y1!)),
        ],
        LayoutPathOperation.quadraticTo => [
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control1), Offset(command.x1!, command.y1!)),
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor), Offset(command.x2!, command.y2!)),
        ],
        LayoutPathOperation.cubicTo => [
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control1), Offset(command.x1!, command.y1!)),
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.control2), Offset(command.x2!, command.y2!)),
          _PathPoint(LayoutShapePointRef(commandIndex: i, kind: LayoutShapePointKind.anchor), Offset(command.x3!, command.y3!)),
        ],
        LayoutPathOperation.close => const <_PathPoint>[],
      };
      if (command.operation == LayoutPathOperation.quadraticTo ||
          command.operation == LayoutPathOperation.cubicTo) {
        final anchor = command.operation == LayoutPathOperation.quadraticTo
            ? Offset(command.x2!, command.y2!)
            : Offset(command.x3!, command.y3!);
        final anchorPoint = Offset(anchor.dx * size.width, anchor.dy * size.height);
        final guidePaint = Paint()
          ..color = pathColor.withValues(alpha: 0.55)
          ..strokeWidth = 1
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(command.x1! * size.width, command.y1! * size.height),
          anchorPoint,
          guidePaint,
        );
        if (command.operation == LayoutPathOperation.cubicTo) {
          canvas.drawLine(
            Offset(command.x2! * size.width, command.y2! * size.height),
            anchorPoint,
            guidePaint,
          );
        }
      }
      for (final handle in handles) {
        final point = Offset(handle.position.dx * size.width, handle.position.dy * size.height);
        final selected = handle.ref == selectedPoint;
        canvas.drawCircle(point, handleRadius, Paint()
          ..color = selected ? selectedHandleColor : handleColor);
        canvas.drawCircle(point, handleRadius, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShapePathPainter oldDelegate) =>
      oldDelegate.definition != definition ||
      oldDelegate.selectedPoint != selectedPoint ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.pathColor != pathColor ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.handleColor != handleColor ||
      oldDelegate.selectedHandleColor != selectedHandleColor ||
      oldDelegate.handleRadius != handleRadius;
}

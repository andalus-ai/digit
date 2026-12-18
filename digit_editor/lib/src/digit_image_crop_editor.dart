import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

/// Interactive, domain-neutral crop surface for an already selected image.
///
/// Coordinates are normalized against the source image. The host supplies
/// decoded preview content separately and owns the document/history boundary.
/// [onPreviewChanged] is transient; [onCommitted] fires once when a pointer
/// gesture ends or an aspect-ratio preset is selected.
class LayoutImageCropEditor extends StatefulWidget {
  const LayoutImageCropEditor({
    required this.crop,
    required this.sourceSize,
    required this.onPreviewChanged,
    required this.onCommitted,
    this.enabled = true,
    this.preview,
    super.key,
  });

  final LayoutNormalizedCrop crop;
  final Size sourceSize;
  final ValueChanged<LayoutNormalizedCrop> onPreviewChanged;
  final ValueChanged<LayoutNormalizedCrop> onCommitted;
  final bool enabled;
  /// Optional host-resolved image preview, already fitted to the source bounds.
  final Widget? preview;

  @override
  State<LayoutImageCropEditor> createState() => _LayoutImageCropEditorState();
}

class _LayoutImageCropEditorState extends State<LayoutImageCropEditor> {
  static const _ratios = <String, double?>{
    'Free': null,
    '1:1': 1,
    '4:3': 4 / 3,
    '16:9': 16 / 9,
  };

  late LayoutNormalizedCrop _crop;
  LayoutNormalizedCrop? _gestureStart;
  Offset? _pointerStart;
  _CropHandle? _activeHandle;
  bool _moveCrop = false;
  String _ratio = 'Free';

  @override
  void initState() {
    super.initState();
    _crop = widget.crop.validated();
  }

  @override
  void didUpdateWidget(covariant LayoutImageCropEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.crop != widget.crop && _gestureStart == null) {
      _crop = widget.crop.validated();
    }
  }

  double get _sourceAspect {
    if (widget.sourceSize.width <= 0 || widget.sourceSize.height <= 0) {
      return 1;
    }
    return widget.sourceSize.width / widget.sourceSize.height;
  }

  void _selectRatio(String label) {
    final ratio = _ratios[label];
    if (ratio == null) {
      setState(() => _ratio = label);
      return;
    }
    // Crop width/height are normalized independently; convert output aspect
    // ratio into normalized-coordinate aspect using the source dimensions.
    final normalizedAspect = ratio / _sourceAspect;
    var width = _crop.width;
    var height = width / normalizedAspect;
    if (height > 1) {
      height = 1;
      width = height * normalizedAspect;
    }
    final next = LayoutNormalizedCrop(
      left: (_crop.left + (_crop.width - width) / 2).clamp(0, 1 - width).toDouble(),
      top: (_crop.top + (_crop.height - height) / 2).clamp(0, 1 - height).toDouble(),
      width: width,
      height: height,
    ).validated();
    setState(() {
      _ratio = label;
      _crop = next;
    });
    widget.onPreviewChanged(next);
    widget.onCommitted(next);
  }

  _CropHandle? _hitHandle(Offset point, Size size) {
    final rect = Rect.fromLTWH(
      _crop.left * size.width,
      _crop.top * size.height,
      _crop.width * size.width,
      _crop.height * size.height,
    );
    final handles = <_CropHandle, Offset>{
      _CropHandle.topLeft: rect.topLeft,
      _CropHandle.topRight: rect.topRight,
      _CropHandle.bottomLeft: rect.bottomLeft,
      _CropHandle.bottomRight: rect.bottomRight,
    };
    for (final entry in handles.entries) {
      if ((point - entry.value).distance <= 24) return entry.key;
    }
    return null;
  }

  void _start(DragStartDetails details, Size size) {
    if (!widget.enabled) return;
    _gestureStart = _crop;
    _pointerStart = details.localPosition;
    _activeHandle = _hitHandle(details.localPosition, size);
    final rect = Rect.fromLTWH(
      _crop.left * size.width,
      _crop.top * size.height,
      _crop.width * size.width,
      _crop.height * size.height,
    );
    _moveCrop = _activeHandle == null && rect.contains(details.localPosition);
  }

  void _update(DragUpdateDetails details, Size size) {
    final start = _gestureStart;
    final origin = _pointerStart;
    if (start == null || origin == null) return;
    final delta = details.localPosition - origin;
    var left = start.left;
    var top = start.top;
    var right = start.left + start.width;
    var bottom = start.top + start.height;
    if (_moveCrop) {
      left = (left + delta.dx / size.width).clamp(0, 1 - start.width).toDouble();
      top = (top + delta.dy / size.height).clamp(0, 1 - start.height).toDouble();
    } else {
      switch (_activeHandle) {
        case _CropHandle.topLeft:
          left = (left + delta.dx / size.width).clamp(0, right - 0.02).toDouble();
          top = (top + delta.dy / size.height).clamp(0, bottom - 0.02).toDouble();
        case _CropHandle.topRight:
          right = (right + delta.dx / size.width).clamp(left + 0.02, 1).toDouble();
          top = (top + delta.dy / size.height).clamp(0, bottom - 0.02).toDouble();
        case _CropHandle.bottomLeft:
          left = (left + delta.dx / size.width).clamp(0, right - 0.02).toDouble();
          bottom = (bottom + delta.dy / size.height).clamp(top + 0.02, 1).toDouble();
        case _CropHandle.bottomRight:
          right = (right + delta.dx / size.width).clamp(left + 0.02, 1).toDouble();
          bottom = (bottom + delta.dy / size.height).clamp(top + 0.02, 1).toDouble();
        case null:
          break;
      }
    }
    final next = LayoutNormalizedCrop(
      left: left,
      top: top,
      width: right - left,
      height: bottom - top,
    ).validated();
    setState(() => _crop = next);
    widget.onPreviewChanged(next);
  }

  void _end(DragEndDetails details) {
    if (_gestureStart == null) return;
    final changed = _crop;
    _gestureStart = null;
    _pointerStart = null;
    _activeHandle = null;
    _moveCrop = false;
    widget.onCommitted(changed);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: _ratios.keys.map((label) => ChoiceChip(
              label: Text(label),
              selected: _ratio == label,
              onSelected: widget.enabled ? (_) => _selectRatio(label) : null,
            )).toList(),
          ),
          const SizedBox(height: 8),
          AspectRatio(
            aspectRatio: _sourceAspect,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (details) => _start(details, size),
                  onPanUpdate: (details) => _update(details, size),
                  onPanEnd: _end,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (widget.preview != null) widget.preview!,
                      CustomPaint(painter: _CropOverlayPainter(_crop)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Drag a corner to crop, or drag inside the frame to reposition it.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
}

enum _CropHandle { topLeft, topRight, bottomLeft, bottomRight }

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter(this.crop);

  final LayoutNormalizedCrop crop;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final rect = Rect.fromLTWH(
      crop.left * size.width,
      crop.top * size.height,
      crop.width * size.width,
      crop.height * size.height,
    );
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.48);
    final cutout = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addRect(rect);
    canvas.drawPath(
      cutout,
      shade,
    );
    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(rect, border);
    final handlePaint = Paint()..color = Colors.white;
    for (final point in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawCircle(point, 6, handlePaint);
      canvas.drawCircle(
        point,
        6,
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.crop.left != crop.left ||
      oldDelegate.crop.top != crop.top ||
      oldDelegate.crop.width != crop.width ||
      oldDelegate.crop.height != crop.height;
}

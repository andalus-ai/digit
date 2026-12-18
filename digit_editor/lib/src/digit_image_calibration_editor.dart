import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

/// Direct-manipulation calibration overlay for a full-source image preview.
///
/// Coordinates remain normalized to the original source rendition, independent
/// of widget size, crop, node geometry and editor viewport. The host supplies
/// trusted dimensions and owns the document/history transaction.
class LayoutImageCalibrationEditor extends StatefulWidget {
  const LayoutImageCalibrationEditor({
    required this.value,
    required this.sourceSize,
    required this.onPreviewChanged,
    required this.onCommitted,
    this.preview,
    this.enabled = true,
    super.key,
  });

  final LayoutImageCalibration value;
  final Size sourceSize;
  final Widget? preview;
  final ValueChanged<LayoutImageCalibration> onPreviewChanged;
  final ValueChanged<LayoutImageCalibration> onCommitted;
  final bool enabled;

  @override
  State<LayoutImageCalibrationEditor> createState() =>
      _LayoutImageCalibrationEditorState();
}

class _LayoutImageCalibrationEditorState
    extends State<LayoutImageCalibrationEditor> {
  late LayoutImageCalibration _value;
  _CalibrationPoint? _activePoint;

  @override
  void initState() {
    super.initState();
    _value = widget.value.validated();
  }

  @override
  void didUpdateWidget(covariant LayoutImageCalibrationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _activePoint == null) {
      _value = widget.value.validated();
    }
  }

  bool get _hasValidSize => widget.sourceSize.width.isFinite &&
      widget.sourceSize.height.isFinite &&
      widget.sourceSize.width > 0 && widget.sourceSize.height > 0;

  void _begin(_CalibrationPoint point) {
    if (widget.enabled && _hasValidSize) _activePoint = point;
  }

  void _move(DragUpdateDetails details) {
    if (_activePoint == null || !_hasValidSize) return;
    final dx = details.delta.dx / widget.sourceSize.width;
    final dy = details.delta.dy / widget.sourceSize.height;
    final current = _value;
    final next = _activePoint == _CalibrationPoint.start
        ? LayoutImageCalibration(
            startX: (current.startX + dx).clamp(0, 1).toDouble(),
            startY: (current.startY + dy).clamp(0, 1).toDouble(),
            endX: current.endX, endY: current.endY,
            knownDistanceMm: current.knownDistanceMm,
            sourcePixelWidth: current.sourcePixelWidth,
            sourcePixelHeight: current.sourcePixelHeight,
          )
        : LayoutImageCalibration(
            startX: current.startX, startY: current.startY,
            endX: (current.endX + dx).clamp(0, 1).toDouble(),
            endY: (current.endY + dy).clamp(0, 1).toDouble(),
            knownDistanceMm: current.knownDistanceMm,
            sourcePixelWidth: current.sourcePixelWidth,
            sourcePixelHeight: current.sourcePixelHeight,
          );
    try {
      final valid = next.validated();
      setState(() => _value = valid);
      widget.onPreviewChanged(valid);
    } on ArgumentError {
      // Do not publish coincident or otherwise invalid reference points.
    }
  }

  void _end(DragEndDetails details) {
    if (_activePoint == null) return;
    _activePoint = null;
    widget.onCommitted(_value);
  }

  Widget _marker(String label, _CalibrationPoint point, double x, double y,
      Color color) => Positioned(
        left: x * widget.sourceSize.width - 24,
        top: y * widget.sourceSize.height - 24,
        width: 48, height: 48,
        child: Semantics(
          label: '$label calibration point. Drag to reposition.',
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _begin(point),
            onPanUpdate: _move,
            onPanEnd: _end,
            child: Center(
              child: Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  color: color, shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                ),
                child: Center(child: Text(label, style: const TextStyle(
                  color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold,
                ))),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!_hasValidSize) {
      return const Text('A valid source image size is required.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: widget.sourceSize.width / widget.sourceSize.height,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.preview != null) widget.preview!,
                CustomPaint(painter: _CalibrationLinePainter(
                  start: Offset(_value.startX * widget.sourceSize.width,
                      _value.startY * widget.sourceSize.height),
                  end: Offset(_value.endX * widget.sourceSize.width,
                      _value.endY * widget.sourceSize.height),
                )),
                _marker('A', _CalibrationPoint.start, _value.startX,
                    _value.startY, Theme.of(context).colorScheme.primary),
                _marker('B', _CalibrationPoint.end, _value.endX,
                    _value.endY, Theme.of(context).colorScheme.tertiary),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A–B: ${_value.sourcePixelDistance.toStringAsFixed(1)} px  •  '
          '${_value.knownDistanceMm.toStringAsFixed(1)} mm  •  '
          '${_value.millimetresPerPixel.toStringAsFixed(6)} mm/px',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text('Drag markers A and B on the original, uncropped image. '
            'The host saves one calibration change when a drag ends.',
          style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

enum _CalibrationPoint { start, end }

class _CalibrationLinePainter extends CustomPainter {
  const _CalibrationLinePainter({required this.start, required this.end});
  final Offset start;
  final Offset end;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.amber..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(start, end, paint);
  }
  @override
  bool shouldRepaint(covariant _CalibrationLinePainter oldDelegate) =>
      oldDelegate.start != start || oldDelegate.end != end;
}
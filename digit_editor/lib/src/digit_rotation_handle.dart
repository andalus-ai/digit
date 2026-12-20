import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Rotation snapping policy shared by pointer and accessible adjustments.
@immutable
class DigitRotationSnapSettings {
  const DigitRotationSnapSettings({
    this.enabled = true,
    this.incrementDegrees = 15,
    this.thresholdDegrees = 2,
  });

  final bool enabled;
  final double incrementDegrees;
  final double thresholdDegrees;

  LayoutRotationSnapSettings validated() {
    if (!incrementDegrees.isFinite ||
        incrementDegrees <= 0 ||
        incrementDegrees > 360) {
      throw ArgumentError.value(incrementDegrees, 'incrementDegrees');
    }
    if (!thresholdDegrees.isFinite ||
        thresholdDegrees < 0 ||
        thresholdDegrees > incrementDegrees / 2) {
      throw ArgumentError.value(thresholdDegrees, 'thresholdDegrees');
    }
    return this;
  }

  double apply(double degrees) {
    if (!degrees.isFinite) throw ArgumentError.value(degrees, 'degrees');
    final normalized = normalizeLayoutRotation(degrees);
    if (!enabled) return normalized;
    final snapped = normalizeLayoutRotation(
      (normalized / incrementDegrees).round() * incrementDegrees,
    );
    final distance = signedLayoutRotationDelta(normalized, snapped).abs();
    return distance <= thresholdDegrees ? snapped : normalized;
  }
}

/// Normalizes a finite angle into the half-open range [0, 360).
double normalizeLayoutRotation(double degrees) {
  if (!degrees.isFinite) throw ArgumentError.value(degrees, 'degrees');
  final result = degrees % 360;
  return result < 0 ? result + 360 : result;
}

/// Returns the shortest signed turn from [fromDegrees] to [toDegrees].
/// The result is in [-180, 180].
double signedLayoutRotationDelta(double fromDegrees, double toDegrees) {
  final delta = normalizeLayoutRotation(toDegrees) -
      normalizeLayoutRotation(fromDegrees);
  if (delta > 180) return delta - 360;
  if (delta < -180) return delta + 360;
  return delta;
}

/// Calculates a rotation from a world/screen-space center and pointer pair.
double layoutRotationFromPointer({
  required Offset center,
  required Offset startPointer,
  required Offset currentPointer,
  required double startDegrees,
  LayoutRotationSnapSettings snapSettings =
      const LayoutRotationSnapSettings(),
}) {
  if (!startDegrees.isFinite) {
    throw ArgumentError.value(startDegrees, 'startDegrees');
  }
  final start = math.atan2(
    startPointer.dy - center.dy,
    startPointer.dx - center.dx,
  );
  final current = math.atan2(
    currentPointer.dy - center.dy,
    currentPointer.dx - center.dx,
  );
  final delta = (current - start) * 180 / math.pi;
  return snapSettings.validated().apply(startDegrees + delta);
}

/// A host-positioned rotation handle for the shared editor selection overlay.
///
/// Position this widget above the selected bounds. [centerGlobal] must be the
/// selection's rotation center in global screen coordinates. Pointer movement
/// emits transient previews; pointer-up emits exactly one committed angle.
/// The host owns document mutation, validation and the undo/history entry.
class DigitRotationHandle extends StatefulWidget {
  const DigitRotationHandle({
    required this.centerGlobal,
    required this.valueDegrees,
    required this.onPreviewChanged,
    required this.onCommitted,
    this.snapSettings = const LayoutRotationSnapSettings(),
    this.enabled = true,
    this.handleSize = 28,
    this.keyboardStepDegrees = 1,
    super.key,
  });

  final Offset centerGlobal;
  final double valueDegrees;
  final ValueChanged<double> onPreviewChanged;
  final ValueChanged<double> onCommitted;
  final LayoutRotationSnapSettings snapSettings;
  final bool enabled;
  final double handleSize;
  final double keyboardStepDegrees;

  @override
  State<DigitRotationHandle> createState() => _LayoutRotationHandleState();
}

class _LayoutRotationHandleState extends State<DigitRotationHandle> {
  Offset? _startPointer;
  double _startDegrees = 0;
  double _previewDegrees = 0;

  @override
  void initState() {
    super.initState();
    _previewDegrees = widget.valueDegrees;
  }

  @override
  void didUpdateWidget(covariant DigitRotationHandle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_startPointer == null && oldWidget.valueDegrees != widget.valueDegrees) {
      _previewDegrees = widget.valueDegrees;
    }
  }

  void _start(DragStartDetails details) {
    if (!widget.enabled) return;
    _startPointer = details.globalPosition;
    _startDegrees = widget.valueDegrees;
    _previewDegrees = _startDegrees;
  }

  void _update(DragUpdateDetails details) {
    final startPointer = _startPointer;
    if (!widget.enabled || startPointer == null) return;
    final next = layoutRotationFromPointer(
      center: widget.centerGlobal,
      startPointer: startPointer,
      currentPointer: details.globalPosition,
      startDegrees: _startDegrees,
      snapSettings: widget.snapSettings,
    );
    setState(() => _previewDegrees = next);
    widget.onPreviewChanged(next);
  }

  void _end(DragEndDetails details) {
    if (_startPointer == null) return;
    _startPointer = null;
    widget.onCommitted(_previewDegrees);
  }

  void _adjust(double delta) {
    if (!widget.enabled) return;
    // Semantic precision adjustments intentionally bypass pointer snapping.
    final next = normalizeLayoutRotation(widget.valueDegrees + delta);
    setState(() => _previewDegrees = next);
    widget.onPreviewChanged(next);
    widget.onCommitted(next);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Rotate selection',
      value: '${_previewDegrees.toStringAsFixed(1)} degrees',
      increasedValue: '${(_previewDegrees + widget.keyboardStepDegrees).toStringAsFixed(1)} degrees',
      decreasedValue: '${(_previewDegrees - widget.keyboardStepDegrees).toStringAsFixed(1)} degrees',
      onIncrease: widget.enabled
          ? () => _adjust(widget.keyboardStepDegrees)
          : null,
      onDecrease: widget.enabled
          ? () => _adjust(-widget.keyboardStepDegrees)
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: widget.enabled ? _start : null,
        onPanUpdate: widget.enabled ? _update : null,
        onPanEnd: widget.enabled ? _end : null,
        child: SizedBox(
          width: widget.handleSize,
          height: widget.handleSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.enabled
                  ? color.primaryContainer
                  : color.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: color.primary, width: 1.5),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 3),
              ],
            ),
            child: Icon(
              Icons.rotate_right,
              size: widget.handleSize * 0.62,
              color: widget.enabled
                  ? color.onPrimaryContainer
                  : color.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}


/// Backward-compatible Layout names for existing editor consumers.
typedef LayoutRotationSnapSettings = DigitRotationSnapSettings;
typedef LayoutRotationHandle = DigitRotationHandle;

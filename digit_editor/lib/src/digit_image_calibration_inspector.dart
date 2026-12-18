import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

/// Edits a two-point physical scale calibration for one immutable image asset.
///
/// Source dimensions must come from trusted host-side image inspection. The
/// normalized endpoints refer to the original source image, not a crop or
/// screen-space coordinate system.
class LayoutImageCalibrationInspector extends StatelessWidget {
  const LayoutImageCalibrationInspector({
    required this.value,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final LayoutImageCalibration value;
  final ValueChanged<LayoutImageCalibration> onChanged;
  final bool enabled;

  void _update({
    double? startX,
    double? startY,
    double? endX,
    double? endY,
    double? knownDistanceMm,
    int? sourcePixelWidth,
    int? sourcePixelHeight,
  }) {
    final next = LayoutImageCalibration(
      startX: startX ?? value.startX,
      startY: startY ?? value.startY,
      endX: endX ?? value.endX,
      endY: endY ?? value.endY,
      knownDistanceMm: knownDistanceMm ?? value.knownDistanceMm,
      sourcePixelWidth: sourcePixelWidth ?? value.sourcePixelWidth,
      sourcePixelHeight: sourcePixelHeight ?? value.sourcePixelHeight,
    );
    try {
      onChanged(next.validated());
    } on ArgumentError {
      // Keep incomplete field edits local; only valid calibrations are emitted.
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Image scale calibration',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Mark two points on the original image and enter their known '
            'physical separation. Coordinates are normalized from 0 to 1.',
          ),
          _field('Known distance (mm)', value.knownDistanceMm,
              (v) => _update(knownDistanceMm: v)),
          _field('Start X', value.startX, (v) => _update(startX: v)),
          _field('Start Y', value.startY, (v) => _update(startY: v)),
          _field('End X', value.endX, (v) => _update(endX: v)),
          _field('End Y', value.endY, (v) => _update(endY: v)),
          _integerField('Source pixel width', value.sourcePixelWidth,
              (v) => _update(sourcePixelWidth: v)),
          _integerField('Source pixel height', value.sourcePixelHeight,
              (v) => _update(sourcePixelHeight: v)),
          Text(
            'Scale: ${value.millimetresPerPixel.toStringAsFixed(6)} mm/pixel',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );

  Widget _field(
    String label,
    double current,
    ValueChanged<double> onSubmit,
  ) =>
      TextFormField(
        key: ValueKey('$label-$current'),
        initialValue: current.toString(),
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onFieldSubmitted: (raw) {
          final parsed = double.tryParse(raw);
          if (parsed != null && parsed.isFinite) onSubmit(parsed);
        },
      );

  Widget _integerField(
    String label,
    int current,
    ValueChanged<int> onSubmit,
  ) =>
      TextFormField(
        key: ValueKey('$label-$current'),
        initialValue: current.toString(),
        enabled: enabled,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        onFieldSubmitted: (raw) {
          final parsed = int.tryParse(raw);
          if (parsed != null) onSubmit(parsed);
        },
      );
}

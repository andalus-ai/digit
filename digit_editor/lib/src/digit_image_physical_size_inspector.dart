import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

/// Precise physical dimensions for a selected image node.
///
/// The callback reports millimetres only. The host owns conversion to editor
/// world geometry and applies the returned size as one history transaction.
class LayoutImagePhysicalSizeInspector extends StatefulWidget {
  const LayoutImagePhysicalSizeInspector({
    required this.widthMm,
    required this.heightMm,
    required this.onChanged,
    this.calibration,
    this.initiallyLockAspectRatio = false,
    this.enabled = true,
    super.key,
  });

  final double widthMm;
  final double heightMm;
  final ValueChanged<Size> onChanged;
  final LayoutImageCalibration? calibration;
  final bool initiallyLockAspectRatio;
  final bool enabled;

  @override
  State<LayoutImagePhysicalSizeInspector> createState() =>
      _LayoutImagePhysicalSizeInspectorState();
}

class _LayoutImagePhysicalSizeInspectorState
    extends State<LayoutImagePhysicalSizeInspector> {
  late bool _lockAspectRatio;

  @override
  void initState() {
    super.initState();
    _lockAspectRatio = widget.initiallyLockAspectRatio;
  }

  double get _aspectRatio {
    final calibration = widget.calibration;
    if (calibration != null) {
      calibration.validated();
      return calibration.sourcePixelWidth / calibration.sourcePixelHeight;
    }
    if (widget.heightMm <= 0 || !widget.heightMm.isFinite) return 1;
    return widget.widthMm / widget.heightMm;
  }

  void _submitWidth(double width) {
    if (!width.isFinite || width <= 0) return;
    final height = _lockAspectRatio ? width / _aspectRatio : widget.heightMm;
    if (height.isFinite && height > 0) widget.onChanged(Size(width, height));
  }

  void _submitHeight(double height) {
    if (!height.isFinite || height <= 0) return;
    final width = _lockAspectRatio ? height * _aspectRatio : widget.widthMm;
    if (width.isFinite && width > 0) widget.onChanged(Size(width, height));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Physical size', style: Theme.of(context).textTheme.titleMedium),
          Row(
            children: [
              Expanded(child: _dimensionField(
                'Width (mm)', widget.widthMm, _submitWidth,
              )),
              const SizedBox(width: 12),
              Expanded(child: _dimensionField(
                'Height (mm)', widget.heightMm, _submitHeight,
              )),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _lockAspectRatio,
            onChanged: widget.enabled
                ? (value) => setState(() => _lockAspectRatio = value ?? false)
                : null,
            title: const Text('Lock aspect ratio'),
            subtitle: Text(widget.calibration == null
                ? 'Preserve the current image proportions.'
                : 'Use the calibrated source-image proportions.'),
          ),
          if (widget.calibration != null) ...[
            Text(
              'Calibrated source size: '
              '${widget.calibration!.physicalDimensions.widthMm.toStringAsFixed(2)} × '
              '${widget.calibration!.physicalDimensions.heightMm.toStringAsFixed(2)} mm',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.enabled
                    ? () {
                        final size = widget.calibration!.physicalDimensions;
                        widget.onChanged(Size(size.widthMm, size.heightMm));
                      }
                    : null,
                icon: const Icon(Icons.straighten),
                label: const Text('Use calibrated source size'),
              ),
            ),
          ],
          Text(
            'Values are in millimetres. The host applies each completed edit '
            'to the selected node as one geometry/history update.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );

  Widget _dimensionField(
    String label,
    double current,
    ValueChanged<double> onSubmit,
  ) =>
      TextFormField(
        key: ValueKey('$label-$current'),
        initialValue: current.toStringAsFixed(2),
        enabled: widget.enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onFieldSubmitted: (raw) {
          final parsed = double.tryParse(raw);
          if (parsed != null && parsed.isFinite && parsed > 0) {
            onSubmit(parsed);
          }
        },
      );
}

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

/// Callback-driven inspector for one placed image.
///
/// This widget edits presentation metadata only. The host decides how patches
/// enter document history, persistence, authorization and revision workflows.
class LayoutImageInspector extends StatelessWidget {
  const LayoutImageInspector({
    required this.value,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final LayoutImagePlacement value;
  final ValueChanged<LayoutImagePlacement> onChanged;
  final bool enabled;

  void _emit(LayoutImagePlacement next) => onChanged(next.validated());

  @override
  Widget build(BuildContext context) {
    final crop = value.crop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Image', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        _InspectorDropdown<LayoutImageFit>(
          label: 'Fit',
          value: value.fit,
          enabled: enabled,
          values: LayoutImageFit.values,
          onChanged: (fit) => _emit(_copy(fit: fit)),
        ),
        _InspectorSlider(
          label: 'Opacity',
          value: value.opacity,
          min: 0,
          max: 1,
          enabled: enabled,
          valueLabel: '${(value.opacity * 100).round()}%',
          onChanged: (opacity) => _emit(_copy(opacity: opacity)),
        ),
        _InspectorSlider(
          label: 'Rotation',
          value: value.rotationDegrees.clamp(-180, 180).toDouble(),
          min: -180,
          max: 180,
          divisions: 360,
          enabled: enabled,
          valueLabel: '${value.rotationDegrees.toStringAsFixed(0)}°',
          onChanged: (degrees) => _emit(_copy(rotationDegrees: degrees)),
        ),
        TextFormField(
          key: ValueKey('rotation-${value.rotationDegrees}'),
          initialValue: value.rotationDegrees.toStringAsFixed(3),
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(labelText: 'Precise rotation (degrees)'),
          onFieldSubmitted: (raw) {
            final degrees = double.tryParse(raw);
            if (degrees != null && degrees.isFinite) {
              _emit(_copy(rotationDegrees: degrees));
            }
          },
        ),
        const Divider(),
        Text('Crop', style: Theme.of(context).textTheme.titleSmall),
        _InspectorSlider(
          label: 'Left',
          value: crop.left,
          min: 0,
          max: 1 - crop.width,
          enabled: enabled,
          valueLabel: crop.left.toStringAsFixed(2),
          onChanged: (left) => _emit(_copy(
            crop: LayoutNormalizedCrop(
              left: left, top: crop.top,
              width: crop.width, height: crop.height,
            ),
          )),
        ),
        _InspectorSlider(
          label: 'Top',
          value: crop.top,
          min: 0,
          max: 1 - crop.height,
          enabled: enabled,
          valueLabel: crop.top.toStringAsFixed(2),
          onChanged: (top) => _emit(_copy(
            crop: LayoutNormalizedCrop(
              left: crop.left, top: top,
              width: crop.width, height: crop.height,
            ),
          )),
        ),
        _InspectorSlider(
          label: 'Width',
          value: crop.width,
          min: 0.001,
          max: 1 - crop.left,
          enabled: enabled,
          valueLabel: crop.width.toStringAsFixed(2),
          onChanged: (width) => _emit(_copy(
            crop: LayoutNormalizedCrop(
              left: crop.left, top: crop.top,
              width: width, height: crop.height,
            ),
          )),
        ),
        _InspectorSlider(
          label: 'Height',
          value: crop.height,
          min: 0.001,
          max: 1 - crop.top,
          enabled: enabled,
          valueLabel: crop.height.toStringAsFixed(2),
          onChanged: (height) => _emit(_copy(
            crop: LayoutNormalizedCrop(
              left: crop.left, top: crop.top,
              width: crop.width, height: height,
            ),
          )),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Flip horizontally'),
          value: value.flipHorizontal,
          onChanged: enabled
              ? (v) => _emit(_copy(flipHorizontal: v))
              : null,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Flip vertically'),
          value: value.flipVertical,
          onChanged: enabled
              ? (v) => _emit(_copy(flipVertical: v))
              : null,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Include in export'),
          value: value.includeInExport,
          onChanged: enabled
              ? (v) => _emit(_copy(includeInExport: v))
              : null,
        ),
        Text(
          'Asset: ${value.asset.assetId} · v${value.asset.version}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  LayoutImagePlacement _copy({
    LayoutImageFit? fit,
    LayoutNormalizedCrop? crop,
    double? opacity,
    double? rotationDegrees,
    bool? flipHorizontal,
    bool? flipVertical,
    bool? includeInExport,
  }) =>
      LayoutImagePlacement(
        asset: value.asset,
        fit: fit ?? value.fit,
        crop: crop ?? value.crop,
        opacity: opacity ?? value.opacity,
        rotationDegrees: rotationDegrees ?? value.rotationDegrees,
        flipHorizontal: flipHorizontal ?? value.flipHorizontal,
        flipVertical: flipVertical ?? value.flipVertical,
        includeInExport: includeInExport ?? value.includeInExport,
        calibration: value.calibration,
      );
}

/// Callback-driven editor for a canvas/floor background presentation.
class LayoutCanvasBackgroundInspector extends StatelessWidget {
  const LayoutCanvasBackgroundInspector({
    required this.value,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final LayoutCanvasBackground value;
  final ValueChanged<LayoutCanvasBackground> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Canvas background',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _InspectorDropdown<LayoutBackgroundKind>(
            label: 'Background type',
            value: value.kind,
            enabled: enabled,
            values: LayoutBackgroundKind.values,
            onChanged: (kind) => onChanged(_withKind(kind).validated()),
          ),
          if (value.kind == LayoutBackgroundKind.solid) ...[
            _ColorArgbField(
              label: 'Background color (ARGB hex)',
              value: value.colorArgb ?? 0xFFFFFFFF,
              enabled: enabled,
              onChanged: (color) => onChanged(_copy(colorArgb: color)),
            ),
          ],
          if (value.kind == LayoutBackgroundKind.linearGradient) ...[
            _InspectorSlider(
              label: 'Gradient angle',
              value: value.gradientAngleDegrees.clamp(0, 360).toDouble(),
              min: 0,
              max: 360,
              divisions: 360,
              enabled: enabled,
              valueLabel: '${value.gradientAngleDegrees.toStringAsFixed(0)}°',
              onChanged: (angle) =>
                  onChanged(_copy(gradientAngleDegrees: angle)),
            ),
            Text(
              '${value.gradientStops.length} gradient stops configured',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (value.kind == LayoutBackgroundKind.pattern) ...[
            _InspectorDropdown<LayoutBackgroundPattern>(
              label: 'Pattern',
              value: value.pattern,
              enabled: enabled,
              values: LayoutBackgroundPattern.values,
              onChanged: (pattern) => onChanged(_copy(pattern: pattern)),
            ),
            _InspectorSlider(
              label: 'Pattern spacing',
              value: value.patternSpacing.clamp(4, 200).toDouble(),
              min: 4,
              max: 200,
              enabled: enabled,
              valueLabel: value.patternSpacing.toStringAsFixed(0),
              onChanged: (spacing) =>
                  onChanged(_copy(patternSpacing: spacing)),
            ),
            _ColorArgbField(
              label: 'Pattern color (ARGB hex)',
              value: value.patternColorArgb,
              enabled: enabled,
              onChanged: (color) =>
                  onChanged(_copy(patternColorArgb: color)),
            ),
          ],
          if (value.kind == LayoutBackgroundKind.image) ...[
            _InspectorDropdown<LayoutImageFit>(
              label: 'Image fit',
              value: value.imageFit,
              enabled: enabled,
              values: LayoutImageFit.values,
              onChanged: (fit) => onChanged(_copy(imageFit: fit)),
            ),
            _InspectorSlider(
              label: 'Image opacity',
              value: value.imageOpacity,
              min: 0,
              max: 1,
              enabled: enabled,
              valueLabel: '${(value.imageOpacity * 100).round()}%',
              onChanged: (opacity) =>
                  onChanged(_copy(imageOpacity: opacity)),
            ),
            Text(
              value.imageAsset == null
                  ? 'No image asset selected'
                  : 'Asset: ${value.imageAsset!.assetId} · v${value.imageAsset!.version}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include background in export'),
            value: value.includeInExport,
            onChanged: enabled
                ? (include) => onChanged(_copy(includeInExport: include))
                : null,
          ),
        ],
      );

  LayoutCanvasBackground _withKind(LayoutBackgroundKind kind) {
    switch (kind) {
      case LayoutBackgroundKind.solid:
        return _copy(kind: kind, colorArgb: value.colorArgb ?? 0xFFFFFFFF);
      case LayoutBackgroundKind.linearGradient:
        return _copy(
          kind: kind,
          gradientStops: value.gradientStops.length >= 2
              ? value.gradientStops
              : const [
                  LayoutGradientStop(position: 0, colorArgb: 0xFFFFFFFF),
                  LayoutGradientStop(position: 1, colorArgb: 0xFFCBD5E1),
                ],
        );
      case LayoutBackgroundKind.pattern:
        return _copy(kind: kind);
      case LayoutBackgroundKind.image:
        if (value.imageAsset == null) return value;
        return _copy(kind: kind);
    }
  }

  LayoutCanvasBackground _copy({
    LayoutBackgroundKind? kind,
    int? colorArgb,
    Iterable<LayoutGradientStop>? gradientStops,
    double? gradientAngleDegrees,
    LayoutBackgroundPattern? pattern,
    double? patternSpacing,
    int? patternColorArgb,
    LayoutAssetVersionRef? imageAsset,
    LayoutImageFit? imageFit,
    LayoutNormalizedCrop? imageCrop,
    double? imageOpacity,
    bool? includeInExport,
  }) =>
      LayoutCanvasBackground(
        kind: kind ?? value.kind,
        colorArgb: colorArgb ?? value.colorArgb,
        gradientStops: gradientStops ?? value.gradientStops,
        gradientAngleDegrees:
            gradientAngleDegrees ?? value.gradientAngleDegrees,
        pattern: pattern ?? value.pattern,
        patternSpacing: patternSpacing ?? value.patternSpacing,
        patternColorArgb: patternColorArgb ?? value.patternColorArgb,
        imageAsset: imageAsset ?? value.imageAsset,
        imageFit: imageFit ?? value.imageFit,
        imageCrop: imageCrop ?? value.imageCrop,
        imageOpacity: imageOpacity ?? value.imageOpacity,
        includeInExport: includeInExport ?? value.includeInExport,
      );
}

class _InspectorDropdown<T extends Enum> extends StatelessWidget {
  const _InspectorDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
    required this.enabled,
  });

  final String label;
  final T value;
  final List<T> values;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        value: value,
        decoration: InputDecoration(labelText: label),
        items: values
            .map((item) => DropdownMenuItem<T>(
                  value: item,
                  child: Text(item.name),
                ))
            .toList(),
        onChanged: enabled
            ? (next) {
                if (next != null) onChanged(next);
              }
            : null,
      );
}

class _InspectorSlider extends StatelessWidget {
  const _InspectorSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    required this.valueLabel,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final bool enabled;
  final String valueLabel;
  final ValueChanged<double> onChanged;
  final int? divisions;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(valueLabel, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          Slider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: enabled && max > min ? onChanged : null,
          ),
        ],
      );
}

class _ColorArgbField extends StatefulWidget {
  const _ColorArgbField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  State<_ColorArgbField> createState() => _ColorArgbFieldState();
}

class _ColorArgbFieldState extends State<_ColorArgbField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.value.toRadixString(16).padLeft(8, '0'));

  @override
  void didUpdateWidget(covariant _ColorArgbField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        _parse(_controller.text) != widget.value) {
      _controller.text = widget.value.toRadixString(16).padLeft(8, '0');
    }
  }

  int? _parse(String source) {
    final normalized = source.trim().replaceFirst('#', '');
    if (normalized.length != 8) return null;
    return int.tryParse(normalized, radix: 16);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _controller,
        enabled: widget.enabled,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixText: '#',
          helperText: '8 hexadecimal digits: AARRGGBB',
        ),
        onSubmitted: (text) {
          final parsed = _parse(text);
          if (parsed != null) widget.onChanged(parsed);
        },
      );
}

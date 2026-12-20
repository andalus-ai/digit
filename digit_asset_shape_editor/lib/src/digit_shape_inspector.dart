import 'package:alhambra_layout_core/layout_core.dart';
import 'package:flutter/material.dart';

const layoutShapeFillColorProperty = 'shapeFillColor';
const layoutShapeStrokeColorProperty = 'shapeStrokeColor';
const layoutShapeStrokeWidthProperty = 'shapeStrokeWidth';
const layoutShapeRotationProperty = 'shapeRotationDegrees';

/// Callback-driven inspector for per-placement shape presentation.
class LayoutShapeInspector extends StatelessWidget {
  const LayoutShapeInspector({
    required this.node,
    required this.onNodeChanged,
    this.defaultFillColor = const Color(0xFFE2E8F0),
    this.defaultStrokeColor = const Color(0xFF334155),
    this.defaultStrokeWidth = 1.5,
    super.key,
  });

  final LayoutNode node;
  final ValueChanged<LayoutNode> onNodeChanged;
  final Color defaultFillColor;
  final Color defaultStrokeColor;
  final double defaultStrokeWidth;

  @override
  Widget build(BuildContext context) {
    final properties = node.properties;
    final fill = _readColor(properties[layoutShapeFillColorProperty], defaultFillColor);
    final stroke = _readColor(properties[layoutShapeStrokeColorProperty], defaultStrokeColor);
    final width = _readWidth(properties[layoutShapeStrokeWidthProperty], defaultStrokeWidth);
    final rotation = _readRotation(properties[layoutShapeRotationProperty]);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Shape appearance', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        _ColorField(label: 'Fill (ARGB hex)', color: fill,
          onChanged: (value) => _update(layoutShapeFillColorProperty, _hex(value))),
        _ColorField(label: 'Stroke (ARGB hex)', color: stroke,
          onChanged: (value) => _update(layoutShapeStrokeColorProperty, _hex(value))),
        const SizedBox(height: 8),
        Text('Stroke width: ${width.toStringAsFixed(1)}'),
        Slider(value: width.clamp(0.1, 32).toDouble(), min: 0.1, max: 32,
          divisions: 319, onChanged: (value) => _update(layoutShapeStrokeWidthProperty, value)),
        const Divider(),
        Text('Rotation: ${rotation.toStringAsFixed(1)}°'),
        Slider(value: rotation, min: -180, max: 180, divisions: 360,
          onChanged: (value) => _update(layoutShapeRotationProperty, value)),
      ],
    );
  }

  void _update(String key, Object value) {
    final properties = node.properties..[key] = value;
    onNodeChanged(node.copyWith(properties: properties));
  }

  static Color _readColor(Object? value, Color fallback) {
    if (value is! String) return fallback;
    final raw = value.replaceFirst('#', '');
    final parsed = int.tryParse(raw, radix: 16);
    if (parsed == null || (raw.length != 6 && raw.length != 8)) return fallback;
    return Color(raw.length == 6 ? 0xFF000000 | parsed : parsed);
  }

  static double _readWidth(Object? value, double fallback) =>
      value is num && value.isFinite ? value.toDouble().clamp(0.1, 32).toDouble() : fallback;

  static double _readRotation(Object? value) =>
      value is num && value.isFinite ? value.toDouble().clamp(-180, 180).toDouble() : 0;

  static String _hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
}

class _ColorField extends StatefulWidget {
  const _ColorField({required this.label, required this.color, required this.onChanged});
  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<_ColorField> createState() => _ColorFieldState();
}

class _ColorFieldState extends State<_ColorField> {
  late final TextEditingController _controller = TextEditingController(text: _format(widget.color));

  static String _format(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ColorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color != widget.color) _controller.text = _format(widget.color);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    decoration: InputDecoration(labelText: widget.label, prefixIcon: const Icon(Icons.palette)),
    onSubmitted: (value) {
      final raw = value.replaceFirst('#', '');
      final parsed = int.tryParse(raw, radix: 16);
      if (parsed != null && (raw.length == 6 || raw.length == 8)) {
        widget.onChanged(Color(raw.length == 6 ? 0xFF000000 | parsed : parsed));
      }
    },
  );
}

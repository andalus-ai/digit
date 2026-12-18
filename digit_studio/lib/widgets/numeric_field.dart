import 'package:flutter/material.dart';

/// A labeled numeric input with inline +/- stepper buttons. Commits on
/// blur or Enter; reverts to the last known-good value on invalid input;
/// never overwrites what the user is actively typing.
///
/// Domain-agnostic — usable anywhere a small numeric property needs to be
/// edited, not tied to any layout/twin concept.
class NumericField extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final int decimals;
  final bool enabled;
  final ValueChanged<double>? onChanged;

  const NumericField({
    super.key,
    required this.label,
    required this.value,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    this.step = 0.1,
    this.decimals = 2,
    this.enabled = true,
    this.onChanged,
  });

  @override
  State<NumericField> createState() => _NumericFieldState();
}

class _NumericFieldState extends State<NumericField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.value));
    _focusNode.addListener(_onFocusChange);
  }

  String _format(double value) => value.toStringAsFixed(widget.decimals);

  void _onFocusChange() {
    if (!_focusNode.hasFocus) _commit(_controller.text);
  }

  void _commit(String text) {
    final parsed = double.tryParse(text);
    if (parsed == null) {
      _controller.text = _format(widget.value);
      return;
    }
    final clamped = parsed.clamp(widget.min, widget.max).toDouble();
    _controller.text = _format(clamped);
    widget.onChanged?.call(clamped);
  }

  void _step(double direction) {
    final next = (widget.value + direction * widget.step).clamp(widget.min, widget.max).toDouble();
    widget.onChanged?.call(next);
  }

  @override
  void didUpdateWidget(covariant NumericField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus) {
      final formatted = _format(widget.value);
      if (formatted != _controller.text) _controller.text = formatted;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
                onSubmitted: _commit,
              ),
            ),
            if (widget.enabled) ...[
              IconButton(
                icon: const Icon(Icons.remove, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: () => _step(-1),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: () => _step(1),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

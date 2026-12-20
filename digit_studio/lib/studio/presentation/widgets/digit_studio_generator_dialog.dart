import 'package:flutter/material.dart';

import '../../domain/digit_schema.dart';
import '../../domain/generators/digit_generator.dart';

/// Parameter-driven generator form shared by every Studio domain generator.
class DigitStudioGeneratorDialog extends StatefulWidget {
  const DigitStudioGeneratorDialog({
    required this.generator,
    required this.base,
    super.key,
  });

  final LayoutGenerator generator;
  final LayoutSchema base;

  @override
  State<DigitStudioGeneratorDialog> createState() =>
      _DigitStudioGeneratorDialogState();
}

class _DigitStudioGeneratorDialogState
    extends State<DigitStudioGeneratorDialog> {
  late final Map<String, num> _values = {
    for (final parameter in widget.generator.parameters)
      parameter.key: parameter.defaultValue,
  };

  num _normalize(GeneratorParam parameter, num value) {
    final bounded = value.clamp(parameter.min, parameter.max);
    return parameter.type == GeneratorParamType.integer
        ? bounded.round()
        : bounded;
  }

  @override
  Widget build(BuildContext context) {
    LayoutSchema? preview;
    Object? previewError;
    try {
      preview = widget.generator.generate(widget.base, _values);
    } catch (error) {
      previewError = error;
    }

    return AlertDialog(
      title: Text(widget.generator.label),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.generator.description),
              const SizedBox(height: 16),
              for (final parameter in widget.generator.parameters) ...[
                TextFormField(
                  key: ValueKey('generator-param-${parameter.key}'),
                  initialValue: _values[parameter.key]!.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  decoration: InputDecoration(
                    labelText: parameter.label,
                    helperText:
                        'Range: ${parameter.min} – ${parameter.max}',
                  ),
                  onChanged: (raw) {
                    final parsed = num.tryParse(raw);
                    if (parsed == null) return;
                    setState(() {
                      _values[parameter.key] = _normalize(parameter, parsed);
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              const Divider(),
              if (preview != null)
                Text(
                  '${preview.elements.length} elements · '
                  '${preview.canvasSize.width.toStringAsFixed(1)} × '
                  '${preview.canvasSize.depth.toStringAsFixed(1)} m',
                  key: const ValueKey('generator-preview-summary'),
                  style: Theme.of(context).textTheme.titleSmall,
                )
              else
                Text(
                  'Preview unavailable: $previewError',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 4),
              Text(
                'Applying replaces the current element set in one undoable step.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const ValueKey('apply-domain-generator'),
          onPressed: preview == null
              ? null
              : () => Navigator.pop(context, preview),
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Generate layout'),
        ),
      ],
    );
  }
}

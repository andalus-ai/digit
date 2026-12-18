import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows [json] read-only with a copy-to-clipboard action. Not tied to any
/// particular document type — pass any title/JSON string.
Future<void> showJsonPreviewDialog(BuildContext context, {required String title, required String json}) {
  return showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        height: 420,
        child: SingleChildScrollView(
          child: SelectableText(json, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: json));
            ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
          },
          child: const Text('Copy'),
        ),
        FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
      ],
    ),
  );
}

/// Lets the user paste text and attempts to [onLoad] it; any exception
/// thrown by [onLoad] is surfaced inline instead of closing the dialog.
Future<void> showJsonPasteDialog(
  BuildContext context, {
  required String title,
  required String hintText,
  required void Function(String json) onLoad,
}) {
  final textController = TextEditingController();
  return showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        height: 320,
        child: TextField(
          controller: textController,
          maxLines: null,
          expands: true,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: InputDecoration(border: const OutlineInputBorder(), hintText: hintText),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            try {
              onLoad(textController.text);
              Navigator.pop(dialogContext);
            } catch (error) {
              ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Invalid input: $error')));
            }
          },
          child: const Text('Load'),
        ),
      ],
    ),
  );
}

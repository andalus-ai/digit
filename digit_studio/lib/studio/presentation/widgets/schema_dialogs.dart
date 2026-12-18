import 'package:flutter/material.dart';

import '../../../widgets/json_preview_dialog.dart';
import '../../application/studio_controller.dart';

/// Thin, Studio-specific wrappers around the generic JSON dialogs in
/// `lib/widgets/json_preview_dialog.dart`. Kept separate from "Save/Open"
/// (`save_load_dialogs.dart`) on purpose — export/import is a portable
/// JSON-file interchange with the outside world, while Save/Open is the
/// Studio's own persistence via `LayoutRepository`.
Future<void> showExportSchemaDialog(BuildContext context, String json) {
  return showJsonPreviewDialog(context, title: 'Layout schema (JSON)', json: json);
}

Future<void> showImportSchemaDialog(BuildContext context, StudioController controller) {
  return showJsonPasteDialog(
    context,
    title: 'Import layout schema (JSON)',
    hintText: 'Paste a layout schema JSON document here…',
    onLoad: controller.importJson,
  );
}

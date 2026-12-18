import 'package:alhambra_digit_core/digit_core.dart';

import '../domain/digit_schema.dart';
import 'digit_studio_document_adapter.dart';

/// Stateless boundary between Studio's application model and the shared
/// Digit editor's canonical document model.
///
/// The bridge deliberately does not own selection, viewport state, gestures,
/// persistence, or operational status. Those remain with Studio/the host.
/// The [DigitStudioDocument] sidecar must be retained for the whole editing
/// session so Studio-only fields survive editor document changes.
abstract final class DigitStudioEditorBridge {
  /// Creates the initial editor snapshot from the current Studio schema.
  static DigitStudioDocument open(LayoutSchema schema) =>
      DigitStudioDocumentAdapter.decode(schema.toJson());

  /// Applies a shared-editor document change and returns the corresponding
  /// Studio schema while retaining the original adapter sidecar.
  ///
  /// Document identity is checked by [DigitStudioDocument.withDocument].
  /// Callers should retain the returned snapshot for the next editor change.
  static ({LayoutSchema schema, DigitStudioDocument snapshot}) applyChange({
    required DigitStudioDocument snapshot,
    required LayoutDocument document,
  }) {
    final nextSnapshot = snapshot.withDocument(document);
    final json = DigitStudioDocumentAdapter.encode(nextSnapshot);
    return (
      schema: LayoutSchema.fromJson(json.cast<String, dynamic>()),
      snapshot: nextSnapshot,
    );
  }
}

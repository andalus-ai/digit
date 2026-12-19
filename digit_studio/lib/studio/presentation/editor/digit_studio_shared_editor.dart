import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';

import '../../application/digit_studio_document_adapter.dart';
import '../../application/digit_studio_editor_session.dart';
import '../../domain/domain_preset.dart';
import '../rendering/digit_studio_renderer_registry.dart';

import '../../application/digit_studio_document_adapter.dart';
import '../../application/digit_studio_editor_session.dart';
import '../../domain/domain_preset.dart';
import '../rendering/digit_studio_renderer_registry.dart';

/// Composes the domain-neutral shared canvas with a host-owned Studio session.
///
/// This adapter is intentionally presentation-only: domain catalogs are
/// translated to renderers here, while document history and the Studio
/// sidecar remain owned by [DigitStudioEditorSession]. Selection remains
/// controlled by the embedding host.
class DigitStudioSharedEditor extends StatelessWidget {
  const DigitStudioSharedEditor({
    required this.session,
    required this.preset,
    required this.selectedNodeIds,
    required this.onSelectionChanged,
    required this.onSessionChanged,
    this.colorOverrides = const {},
    this.showLabels = true,
    this.showGrid = true,
    this.gridSize,
    this.createEditorId,
    super.key,
  });

  final DigitStudioEditorSession session;
  final DomainPreset preset;
  final List<String> selectedNodeIds;
  final ValueChanged<List<String>> onSelectionChanged;
  final ValueChanged<DigitStudioDocument> onSessionChanged;
  final Map<String, Color> colorOverrides;
  final bool showLabels;
  final bool showGrid;
  final double? gridSize;

  /// Optional host ID factory for deterministic, collision-safe editor IDs.
  final String Function(String prefix)? createEditorId;

  @override
  Widget build(BuildContext context) {
    // Capture the revision represented by this widget configuration. A
    // completed edit based on an older render is rejected by the session.
    final expectedRevision = session.document.revision;

    return LayoutEditorCanvas(
      document: session.document,
      registry: DigitStudioRendererRegistry.forPreset(
        preset,
        colorOverrides: colorOverrides,
        showLabels: showLabels,
      ),
      selectedNodeIds: selectedNodeIds,
      onSelectionChanged: onSelectionChanged,
      gridSize: gridSize ?? preset.defaultGridSize,
      showGrid: showGrid,
      createEditorId: createEditorId,
      historyMode: LayoutEditorHistoryMode.hostManaged,
      canUndo: session.canUndo,
      canRedo: session.canRedo,
      onDocumentChanged: (next) {
        final snapshot = session.commit(
          next,
          expectedRevision: expectedRevision,
        );
        onSessionChanged(snapshot);
      },
      onUndoRequested: () {
        if (session.canUndo) onSessionChanged(session.undo());
      },
      onRedoRequested: () {
        if (session.canRedo) onSessionChanged(session.redo());
      },
    );
  }
}

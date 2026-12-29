import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';

import '../../application/digit_studio_document_adapter.dart';
import '../../application/digit_studio_editor_session.dart';
import '../../application/digit_studio_host_controller.dart';
import '../../domain/domain_preset.dart';
import '../rendering/digit_studio_renderer_registry.dart';

/// Composes the domain-neutral shared canvas with a paired Studio session.
///
/// This lower-level adapter remains available for hosts that manage their own
/// session notifications and selection state. New Studio routes should prefer
/// [DigitStudioHostEditor], which routes every document and selection change
/// through the single [DigitStudioHostController] boundary.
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
  final String Function(String prefix)? createEditorId;

  @override
  Widget build(BuildContext context) {
    final expectedRevision = session.document.revision;
    return _DigitStudioCanvas(
      document: session.document,
      preset: preset,
      selectedNodeIds: selectedNodeIds,
      onSelectionChanged: onSelectionChanged,
      gridSize: gridSize ?? preset.defaultGridSize,
      showGrid: showGrid,
      createEditorId: createEditorId,
      canUndo: session.canUndo,
      canRedo: session.canRedo,
      onDocumentChanged: (next) {
        onSessionChanged(
          session.commit(next, expectedRevision: expectedRevision),
        );
      },
      onUndoRequested: () {
        if (session.canUndo) onSessionChanged(session.undo());
      },
      onRedoRequested: () {
        if (session.canRedo) onSessionChanged(session.redo());
      },
      colorOverrides: colorOverrides,
      showLabels: showLabels,
      snapToGrid: true,
      enableKeyboardShortcuts: true,
    );
  }
}

/// Shared canvas bound to the session-backed Studio host controller.
///
/// The widget listens to host notifications itself. Selection, document
/// commits and undo/redo all pass through the same controller, so a mounted
/// canvas cannot accidentally create a parallel selection model or bypass
/// the authoritative session history.
class DigitStudioHostEditor extends StatelessWidget {
  const DigitStudioHostEditor({
    required this.host,
    required this.preset,
    this.colorOverrides = const {},
    this.showLabels = true,
    this.showGrid = true,
    this.gridSize,
    this.createEditorId,
    super.key,
  });

  final DigitStudioHostController host;
  final DomainPreset preset;
  final Map<String, Color> colorOverrides;
  final bool showLabels;
  final bool showGrid;
  final double? gridSize;
  final String Function(String prefix)? createEditorId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: host,
      builder: (context, _) {
        final state = host.state;
        // Capture the exact revision represented by this canvas build. The
        // host rejects stale callbacks if a newer document was committed.
        final expectedRevision = state.document.revision;
        return _DigitStudioCanvas(
          document: state.document,
          preset: preset,
          selectedNodeIds: state.selectedNodeIds.toList(growable: false),
          onSelectionChanged: host.setSelection,
          canUndo: state.canUndo,
          canRedo: state.canRedo,
          onDocumentChanged: (next) {
            host.commit(next, expectedRevision: expectedRevision);
          },
          onUndoRequested: host.undo,
          onRedoRequested: host.redo,
          colorOverrides: colorOverrides,
          showLabels: showLabels,
          showGrid: showGrid,
          snapToGrid: state.snapToGrid,
          enableKeyboardShortcuts: false,
          gridSize: gridSize ?? preset.defaultGridSize,
          createEditorId: createEditorId,
        );
      },
    );
  }
}

class _DigitStudioCanvas extends StatelessWidget {
  const _DigitStudioCanvas({
    required this.document,
    required this.preset,
    required this.selectedNodeIds,
    required this.onSelectionChanged,
    required this.canUndo,
    required this.canRedo,
    required this.onDocumentChanged,
    required this.onUndoRequested,
    required this.onRedoRequested,
    required this.colorOverrides,
    required this.showLabels,
    required this.showGrid,
    required this.snapToGrid,
    required this.enableKeyboardShortcuts,
    required this.gridSize,
    required this.createEditorId,
  });

  final LayoutDocument document;
  final DomainPreset preset;
  final List<String> selectedNodeIds;
  final ValueChanged<List<String>> onSelectionChanged;
  final bool canUndo;
  final bool canRedo;
  final ValueChanged<LayoutDocument> onDocumentChanged;
  final VoidCallback onUndoRequested;
  final VoidCallback onRedoRequested;
  final Map<String, Color> colorOverrides;
  final bool showLabels;
  final bool showGrid;
  final bool snapToGrid;
  final bool enableKeyboardShortcuts;
  final double gridSize;
  final String Function(String prefix)? createEditorId;

  @override
  Widget build(BuildContext context) {
    return LayoutEditorCanvas(
      document: document,
      registry: DigitStudioRendererRegistry.forPreset(
        preset,
        colorOverrides: colorOverrides,
        showLabels: showLabels,
      ),
      selectedNodeIds: selectedNodeIds,
      onSelectionChanged: onSelectionChanged,
      gridSize: gridSize,
      showGrid: showGrid,
      snapToGrid: snapToGrid,
      createEditorId: createEditorId,
      historyMode: DigitEditorHistoryMode.hostControlled,
      enableKeyboardShortcuts: enableKeyboardShortcuts,
      canUndo: canUndo,
      canRedo: canRedo,
      onDocumentChanged: onDocumentChanged,
      onUndoRequested: onUndoRequested,
      onRedoRequested: onRedoRequested,
    );
  }
}

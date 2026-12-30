import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/digit_studio_host_controller.dart';
import '../application/digit_studio_persistence_coordinator.dart';
import '../application/repository_providers.dart';
import '../domain/domain_preset.dart';
import '../domain/digit_schema.dart';
import '../domain/generators/generator_registry.dart';
import '../application/studio_state.dart';
import 'widgets/digit_studio_generator_dialog.dart';
import 'editor/digit_studio_shared_editor.dart';
import 'widgets/paired_inspector_panel.dart';
import 'widgets/paired_layer_panel.dart';

/// Opt-in Studio route backed by the paired Core + Studio document session.
///
/// The legacy Studio screen remains the default route until this screen has
/// equivalent generator, keyboard, operation-viewer, responsive and optional 3D support.
/// The caller supplies the complete Studio JSON so unknown extension fields
/// are retained from the moment the document is opened.
class DigitStudioPairedScreen extends ConsumerStatefulWidget {
  const DigitStudioPairedScreen({
    required this.initialDocumentJson,
    super.key,
  });

  final Map<String, Object?> initialDocumentJson;

  @override
  ConsumerState<DigitStudioPairedScreen> createState() =>
      _DigitStudioPairedScreenState();
}

class _DigitStudioPairedScreenState
    extends ConsumerState<DigitStudioPairedScreen> {
  late final DigitStudioHostController _host;
  late final DigitStudioPersistenceCoordinator _persistence;
  late final FocusNode _keyboardFocusNode;
  int _compactDestination = 0;
  bool _tabletShowPalette = true;
  bool _tabletShowInspector = true;

  @override
  void initState() {
    super.initState();
    _host = DigitStudioHostController.openJson(widget.initialDocumentJson);
    _keyboardFocusNode = FocusNode(debugLabel: 'Digit Studio keyboard commands');
    _persistence = DigitStudioPersistenceCoordinator(
      host: _host,
      repository: ref.read(pairedLayoutRepositoryProvider),
    );
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    _host.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      final savedCurrentSnapshot = await _persistence.save();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedCurrentSnapshot
                ? 'Layout saved'
                : 'Saved an earlier revision; newer edits remain unsaved',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $error')),
      );
    }
  }

  Future<void> _open() async {
    final id = await showDialog<String>(
      context: context,
      builder: (_) => const _PairedOpenLayoutDialog(),
    );
    if (id == null || !mounted) return;

    if (_host.isDirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Discard unsaved changes?'),
          content: const Text(
            'Opening another layout replaces the current paired document.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Discard and open'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }

    try {
      final loaded = await _persistence.load(id);
      if (!mounted) return;
      if (!loaded) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Layout no longer exists')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Open failed: $error')),
      );
    }
  }

  KeyEventResult _handleKeyboardEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Preserve native text editing shortcuts (undo, select-all, etc.).
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    final textEditingFocused =
        focusedContext?.widget is EditableText ||
        focusedContext?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (textEditingFocused) return KeyEventResult.ignored;

    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    final shift = keyboard.isShiftPressed;
    final key = event.logicalKey;
    final selected = _host.state.selectedNodeIds;

    if (command) {
      if (key == LogicalKeyboardKey.keyS) {
        _save();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyO) {
        _open();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyZ) {
        if (shift) {
          _host.redo();
        } else {
          _host.undo();
        }
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyY) {
        _host.redo();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyD && selected.isNotEmpty) {
        _runDocumentCommand(() => _host.duplicateNodes(selected));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyG && selected.length > 1) {
        _runDocumentCommand(() {
          if (shift) {
            _host.ungroupNodes(selected);
          } else {
            _host.groupNodes(selected);
          }
        });
        return KeyEventResult.handled;
      }
    }

    if (!command && selected.isNotEmpty && keyboard.isAltPressed) {
      final direction = switch (key) {
        LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
        LogicalKeyboardKey.arrowRight => const Offset(1, 0),
        LogicalKeyboardKey.arrowUp => const Offset(0, -1),
        LogicalKeyboardKey.arrowDown => const Offset(0, 1),
        _ => Offset.zero,
      };
      if (direction != Offset.zero) {
        final gridSize = _host.state.snapToGrid
            ? _host.state.schema.gridSize
            : 1.0;
        final multiplier = shift ? 10.0 : 1.0;
        _runDocumentCommand(() => _host.resizeSelectedNodes(
          deltaWidth: direction.dx * gridSize * multiplier,
          deltaHeight: direction.dy * gridSize * multiplier,
        ));
        return KeyEventResult.handled;
      }
    }

    if (!command && selected.isNotEmpty && !keyboard.isAltPressed) {
      if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.keyE) {
        _runDocumentCommand(() => _host.rotateSelectedNodes(
          deltaDegrees: key == LogicalKeyboardKey.keyQ ? -5 : 5,
        ));
        return KeyEventResult.handled;
      }
    }

    if (!command && selected.isNotEmpty) {
      final direction = switch (key) {
        LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
        LogicalKeyboardKey.arrowRight => const Offset(1, 0),
        LogicalKeyboardKey.arrowUp => const Offset(0, -1),
        LogicalKeyboardKey.arrowDown => const Offset(0, 1),
        _ => Offset.zero,
      };
      if (direction != Offset.zero) {
        final gridSize = _host.state.snapToGrid
            ? _host.state.schema.gridSize
            : 1.0;
        final multiplier = shift ? 10.0 : 1.0;
        _runDocumentCommand(() => _host.moveSelectedNodes(
          deltaX: direction.dx * gridSize * multiplier,
          deltaY: direction.dy * gridSize * multiplier,
        ));
        return KeyEventResult.handled;
      }
    }

    if (!command &&
        selected.isNotEmpty &&
        (key == LogicalKeyboardKey.delete ||
            key == LogicalKeyboardKey.backspace)) {
      _runDocumentCommand(() => _host.removeNodesCascade(selected));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _runDocumentCommand(VoidCallback command) {
    try {
      command();
    } on StateError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message.toString())),
      );
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message?.toString() ?? 'Command failed')),
      );
    }
  }

  Future<void> _showCompactPanel({
    required String title,
    required Widget Function(BuildContext sheetContext) builder,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierLabel: 'Close $title panel',
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.68,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(sheetContext).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close panel',
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: builder(sheetContext)),
          ],
        ),
      ),
    );
    if (mounted) _keyboardFocusNode.requestFocus();
  }

  Widget _buildInspectorTabs() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Inspector', icon: Icon(Icons.tune)),
              Tab(text: 'Layers', icon: Icon(Icons.layers_outlined)),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                DigitStudioPairedInspectorPanel(host: _host),
                DigitStudioPairedLayerPanel(host: _host),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _host,
      builder: (context, _) {
        final state = _host.state;
        final preset = DomainPresets.byId(state.schema.domainType);
        final generator = GeneratorRegistry.forDomain(state.schema.domainType);
        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 720;
            final tablet = constraints.maxWidth >= 720 && constraints.maxWidth < 1200;
            final showPalette = !tablet || _tabletShowPalette;
            final showInspector = !tablet || _tabletShowInspector;
            final paletteWidth = constraints.maxWidth >= 1200 ? 216.0 : 176.0;
            final inspectorWidth = constraints.maxWidth >= 1200 ? 292.0 : 260.0;

            return Focus(
              focusNode: _keyboardFocusNode,
              autofocus: true,
              onKeyEvent: _handleKeyboardEvent,
              child: Scaffold(
                appBar: AppBar(
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(state.schema.name)),
                      const SizedBox(width: 8),
                      if (_host.isDirty)
                        const Tooltip(
                          message: 'Unsaved changes',
                          child: Icon(Icons.circle, size: 9, color: Colors.orange),
                        )
                      else
                        const Tooltip(
                          message: 'All changes saved',
                          child: Icon(Icons.check_circle_outline, size: 17),
                        ),
                    ],
                  ),
                  actions: [
                    if (tablet)
                      IconButton(
                        key: const ValueKey('paired-toggle-palette'),
                        tooltip: _tabletShowPalette ? 'Hide palette' : 'Show palette',
                        onPressed: () => setState(
                          () => _tabletShowPalette = !_tabletShowPalette,
                        ),
                        icon: const Icon(Icons.widgets_outlined),
                      ),
                    if (tablet)
                      IconButton(
                        key: const ValueKey('paired-toggle-inspector'),
                        tooltip: _tabletShowInspector
                            ? 'Hide inspector'
                            : 'Show inspector',
                        onPressed: () => setState(
                          () => _tabletShowInspector = !_tabletShowInspector,
                        ),
                        icon: const Icon(Icons.tune),
                      ),
                    IconButton(
                      tooltip: 'Undo',
                      onPressed: state.canUndo ? _host.undo : null,
                      icon: const Icon(Icons.undo),
                    ),
                    IconButton(
                      tooltip: 'Redo',
                      onPressed: state.canRedo ? _host.redo : null,
                      icon: const Icon(Icons.redo),
                    ),
                    if (generator != null)
                      IconButton(
                        tooltip: 'Generate layout',
                        onPressed: state.mode == StudioMode.design
                            ? () async {
                                final generated = await showDialog<LayoutSchema>(
                                  context: context,
                                  builder: (_) => DigitStudioGeneratorDialog(
                                    generator: generator,
                                    base: state.schema,
                                  ),
                                );
                                if (generated == null || !mounted) return;
                                try {
                                  _host.applyGeneratedSchema(generated);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Generated ${generated.elements.length} elements',
                                      ),
                                    ),
                                  );
                                } catch (error) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Generation failed: $error')),
                                  );
                                }
                              }
                            : null,
                        icon: const Icon(Icons.auto_awesome_outlined),
                      ),
                    IconButton(
                      tooltip: 'Save paired document',
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                    ),
                    IconButton(
                      tooltip: 'Open saved layout',
                      onPressed: _open,
                      icon: const Icon(Icons.folder_open_outlined),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: compact
                    ? SizedBox.expand(
                        key: const ValueKey('paired-compact-workspace'),
                        child: DigitStudioHostEditor(
                          key: const ValueKey('paired-host-editor'),
                          host: _host,
                          preset: preset,
                        ),
                      )
                    : Row(
                        key: const ValueKey('paired-wide-workspace'),
                        children: [
                          if (showPalette) ...[
                            SizedBox(
                              width: paletteWidth,
                              child: _PairedElementPalette(
                                preset: preset,
                                onAdd: (type) => _host.addElement(
                                  type,
                                  const LayoutPoint(2, 2),
                                ),
                              ),
                            ),
                            const VerticalDivider(width: 1),
                          ],
                          Expanded(
                            child: DigitStudioHostEditor(
                              key: const ValueKey('paired-host-editor'),
                              host: _host,
                              preset: preset,
                            ),
                          ),
                          if (showInspector) ...[
                            const VerticalDivider(width: 1),
                            SizedBox(
                              width: inspectorWidth,
                              child: _buildInspectorTabs(),
                            ),
                          ],
                        ],
                      ),
                bottomNavigationBar: compact
                    ? NavigationBar(
                        key: const ValueKey('paired-compact-navigation'),
                        selectedIndex: _compactDestination,
                        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.widgets_outlined),
                            label: 'Palette',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.tune),
                            label: 'Inspector',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.layers_outlined),
                            label: 'Layers',
                          ),
                        ],
                        onDestinationSelected: (index) {
                          setState(() => _compactDestination = index);
                          final title = ['Palette', 'Inspector', 'Layers'][index];
                          _showCompactPanel(
                            title: title,
                            builder: (sheetContext) {
                              switch (index) {
                                case 0:
                                  return _PairedElementPalette(
                                    preset: preset,
                                    onAdd: (type) {
                                      Navigator.of(sheetContext).pop();
                                      _host.addElement(type, const LayoutPoint(2, 2));
                                    },
                                  );
                                case 1:
                                  return AnimatedBuilder(
                                    animation: _host,
                                    builder: (context, _) =>
                                        DigitStudioPairedInspectorPanel(host: _host),
                                  );
                                default:
                                  return AnimatedBuilder(
                                    animation: _host,
                                    builder: (context, _) =>
                                        DigitStudioPairedLayerPanel(host: _host),
                                  );
                              }
                            },
                          );
                        },
                      )
                    : null,
              ),
            );
          },
        );
      },
    );
  }
}

class _PairedElementPalette extends StatelessWidget {
  const _PairedElementPalette({
    required this.preset,
    required this.onAdd,
  });

  final DomainPreset preset;
  final ValueChanged<ElementTypeDef> onAdd;

  @override
  Widget build(BuildContext context) {
    final categories = <String, List<ElementTypeDef>>{};
    for (final type in preset.elementTypes) {
      categories.putIfAbsent(type.category, () => []).add(type);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Text('ELEMENTS', style: Theme.of(context).textTheme.labelLarge),
        ),
        for (final entry in categories.entries)
          ExpansionTile(
            initiallyExpanded: true,
            title: Text(entry.key),
            children: [
              for (final type in entry.value)
                Semantics(
                  button: true,
                  label: 'Add ${type.label}',
                  hint: 'Adds this element to the canvas',
                  child: ListTile(
                    minTileHeight: 56,
                  leading: Icon(
                    type.shape == ElementShape.circle
                        ? Icons.circle_outlined
                        : Icons.crop_square,
                  ),
                  title: Text(type.label),
                    trailing: const Icon(Icons.add),
                    onTap: () => onAdd(type),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _PairedOpenLayoutDialog extends ConsumerWidget {
  const _PairedOpenLayoutDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layouts = ref.watch(savedLayoutsProvider);
    return AlertDialog(
      title: const Text('Open saved layout'),
      content: SizedBox(
        width: 420,
        height: 360,
        child: layouts.when(
          data: (items) => items.isEmpty
              ? const Center(child: Text('No saved layouts yet.'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      title: Text(item.name),
                      subtitle: Text(
                        '${DomainPresets.byId(item.domainType).label} · '
                        '${item.elements.length} elements',
                      ),
                      onTap: () => Navigator.pop(context, item.id),
                    );
                  },
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Text('Failed to load layouts: $error'),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

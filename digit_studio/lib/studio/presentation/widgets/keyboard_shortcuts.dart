import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/studio_controller.dart';
import '../../application/studio_state.dart';
import '../../domain/geometry.dart';

/// Wraps [child] with the Workbench's keyboard shortcuts:
///
/// - Delete / Backspace — remove selection
/// - Ctrl/Cmd+Z — undo, Ctrl/Cmd+Shift+Z or Ctrl/Cmd+Y — redo
/// - Ctrl/Cmd+D — duplicate selection
/// - Ctrl/Cmd+A — select all
/// - Escape — clear selection
/// - Arrow keys — nudge selection by 0.1m (1m with Shift)
///
/// Only active in design mode. A focused `TextField` elsewhere (e.g. the
/// Inspector's label field) consumes its own key events first as part of
/// normal Flutter text-editing behavior, so these shortcuts don't fire
/// while the user is typing there.
class StudioKeyboardShortcuts extends ConsumerWidget {
  final Widget child;

  const StudioKeyboardShortcuts({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) => _handleKey(ref, event),
      child: child,
    );
  }

  KeyEventResult _handleKey(WidgetRef ref, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final state = ref.read(studioControllerProvider);
    if (state.mode != StudioMode.design) return KeyEventResult.ignored;

    final controller = ref.read(studioControllerProvider.notifier);
    final isCtrl = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.backspace) {
      controller.removeSelected();
      return KeyEventResult.handled;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ && isShift) {
      controller.redo();
      return KeyEventResult.handled;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ) {
      controller.undo();
      return KeyEventResult.handled;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyY) {
      controller.redo();
      return KeyEventResult.handled;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyD) {
      controller.duplicateSelected();
      return KeyEventResult.handled;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyA) {
      controller.selectAll();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      controller.clearSelection();
      return KeyEventResult.handled;
    }

    final step = isShift ? 1.0 : 0.1;
    if (key == LogicalKeyboardKey.arrowLeft) {
      controller.nudgeSelected(Point2D(-step, 0));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      controller.nudgeSelected(Point2D(step, 0));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      controller.nudgeSelected(Point2D(0, -step));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      controller.nudgeSelected(Point2D(0, step));
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}

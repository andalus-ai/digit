import 'package:alhambra_layout_core/layout_core.dart';

/// Identifies one editable point on a normalized path command.
enum LayoutShapePointKind { anchor, control1, control2 }

/// Immutable path edits for an unpublished shape draft. Coordinates stay 0..1.
abstract final class LayoutShapePathEditing {
  static LayoutShapeDefinition movePoint(LayoutShapeDefinition source, {required int commandIndex, required LayoutShapePointKind point, required double x, required double y}) {
    source.validated();
    if (!x.isFinite || !y.isFinite || x < 0 || x > 1 || y < 0 || y > 1) throw ArgumentError('Edited points must be finite and normalized to 0..1.');
    if (commandIndex < 0 || commandIndex >= source.commands.length) throw RangeError.index(commandIndex, source.commands, 'commandIndex');
    final old = source.commands[commandIndex];
    final next = switch ((old.operation, point)) {
      (LayoutPathOperation.moveTo, LayoutShapePointKind.anchor) || (LayoutPathOperation.lineTo, LayoutShapePointKind.anchor) => LayoutPathCommand(operation: old.operation, x1: x, y1: y),
      (LayoutPathOperation.quadraticTo, LayoutShapePointKind.control1) => LayoutPathCommand(operation: old.operation, x1: x, y1: y, x2: old.x2, y2: old.y2),
      (LayoutPathOperation.quadraticTo, LayoutShapePointKind.anchor) => LayoutPathCommand(operation: old.operation, x1: old.x1, y1: old.y1, x2: x, y2: y),
      (LayoutPathOperation.cubicTo, LayoutShapePointKind.control1) => LayoutPathCommand(operation: old.operation, x1: x, y1: y, x2: old.x2, y2: old.y2, x3: old.x3, y3: old.y3),
      (LayoutPathOperation.cubicTo, LayoutShapePointKind.control2) => LayoutPathCommand(operation: old.operation, x1: old.x1, y1: old.y1, x2: x, y2: y, x3: old.x3, y3: old.y3),
      (LayoutPathOperation.cubicTo, LayoutShapePointKind.anchor) => LayoutPathCommand(operation: old.operation, x1: old.x1, y1: old.y1, x2: old.x2, y2: old.y2, x3: x, y3: y),
      _ => throw ArgumentError('The selected point does not exist on this command.'),
    };
    final commands = [...source.commands]..[commandIndex] = next;
    return LayoutShapeDefinition(reference: source.reference, displayName: source.displayName, description: source.description, commands: commands).validated();
  }

  static LayoutShapeDefinition replaceCommand(LayoutShapeDefinition source, {required int commandIndex, required LayoutPathCommand command}) {
    source.validated();
    if (commandIndex < 0 || commandIndex >= source.commands.length) throw RangeError.index(commandIndex, source.commands, 'commandIndex');
    final commands = [...source.commands]..[commandIndex] = command;
    return LayoutShapeDefinition(reference: source.reference, displayName: source.displayName, description: source.description, commands: commands).validated();
  }
}

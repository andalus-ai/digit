import 'package:alhambra_layout_core/layout_core.dart';
import 'layout_composite_shape_editing.dart';

/// Selection by durable part IDs. It survives reorder and immutable definition
/// replacement as long as the owning composite asset version is unchanged.
final class LayoutCompositePartSelection {
  LayoutCompositePartSelection._(this.partIds, this.definitionIdentity);

  factory LayoutCompositePartSelection.empty(
    LayoutCompositeShapeDefinition definition,
  ) {
    definition.validated();
    _requireStableIds(definition);
    return LayoutCompositePartSelection._(const <String>{}, definition);
  }

  factory LayoutCompositePartSelection.single(
    LayoutCompositeShapeDefinition definition,
    int index,
  ) {
    definition.validated();
    _requireStableIds(definition);
    if (index < 0 || index >= definition.parts.length) {
      throw RangeError.index(index, definition.parts, 'selectedPart');
    }
    return LayoutCompositePartSelection._(
      Set.unmodifiable({definition.parts[index].partId!}),
      definition,
    );
  }

  final Set<String> partIds;
  final LayoutCompositeShapeDefinition definitionIdentity;

  /// Compatibility view for callers that still render index-based highlights.
  /// Indices are always resolved against the original definition snapshot.
  Set<int> get indices => {
    for (var i = 0; i < definitionIdentity.parts.length; i++)
      if (partIds.contains(definitionIdentity.parts[i].partId)) i,
  };

  bool get isEmpty => partIds.isEmpty;
  bool get isNotEmpty => partIds.isNotEmpty;
  int get length => partIds.length;

  LayoutCompositePartSelection validate(
    LayoutCompositeShapeDefinition definition,
  ) {
    definition.validated();
    _requireStableIds(definition);
    if (!_sameCompositeVersion(definitionIdentity, definition)) {
      throw StateError('Part selection belongs to a different composite asset version.');
    }
    final available = definition.parts.map((part) => part.partId!).toSet();
    if (!available.containsAll(partIds)) {
      throw StateError('One or more selected part IDs no longer exist.');
    }
    return this;
  }

  LayoutCompositePartSelection toggle(
    LayoutCompositeShapeDefinition definition,
    int index,
  ) {
    validate(definition);
    if (index < 0 || index >= definition.parts.length) {
      throw RangeError.index(index, definition.parts, 'index');
    }
    final next = {...partIds};
    final id = definition.parts[index].partId!;
    if (!next.add(id)) next.remove(id);
    return LayoutCompositePartSelection._(Set.unmodifiable(next), definition);
  }

  LayoutCompositePartSelection selectAll(
    LayoutCompositeShapeDefinition definition,
  ) {
    validate(definition);
    return LayoutCompositePartSelection._(
      Set.unmodifiable(definition.parts.map((part) => part.partId!).toSet()),
      definition,
    );
  }

  LayoutCompositePartSelection clear(
    LayoutCompositeShapeDefinition definition,
  ) => LayoutCompositePartSelection.empty(definition);

  static void _requireStableIds(LayoutCompositeShapeDefinition definition) {
    if (definition.parts.any((part) => part.partId == null)) {
      throw StateError(
        'Normalize legacy parts with withStablePartIds before selecting them.',
      );
    }
  }

  static bool _sameCompositeVersion(
    LayoutCompositeShapeDefinition a,
    LayoutCompositeShapeDefinition b,
  ) =>
      a.reference.assetId == b.reference.assetId &&
      a.reference.version == b.reference.version;
}

/// Immutable, in-memory clipboard payload. It contains references only; asset
/// bytes, permissions and catalog resolution remain host responsibilities.
final class LayoutCompositePartClipboard {
  LayoutCompositePartClipboard(Iterable<LayoutShapePart> parts)
      : parts = List.unmodifiable(parts) {
    if (this.parts.isEmpty) {
      throw ArgumentError('Clipboard must contain at least one part.');
    }
    for (final part in this.parts) {
      part.validate();
    }
  }

  final List<LayoutShapePart> parts;
}

/// Multi-part editing and keyboard command primitives.
abstract final class LayoutCompositePartWorkflow {
  static LayoutCompositeShapeDefinition moveSelected(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartSelection selection, {
    required double dx,
    required double dy,
  }) {
    selection.validate(source);
    if (!dx.isFinite || !dy.isFinite) {
      throw ArgumentError('Movement must be finite.');
    }
    var result = source;
    for (final id in selection.partIds) {
      final index = result.parts.indexWhere((part) => part.partId == id);
      final part = result.parts[index];
      result = LayoutCompositeShapeEditing.updatePart(
        result,
        partIndex: index,
        left: part.left + dx,
        top: part.top + dy,
      );
    }
    return result;
  }

  static LayoutCompositeShapeDefinition rotateSelected(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartSelection selection, {
    required double deltaDegrees,
  }) {
    selection.validate(source);
    if (!deltaDegrees.isFinite) {
      throw ArgumentError.value(deltaDegrees, 'deltaDegrees');
    }
    var result = source;
    for (final id in selection.partIds) {
      final index = result.parts.indexWhere((part) => part.partId == id);
      final part = result.parts[index];
      result = LayoutCompositeShapeEditing.rotatePart(
        result,
        partIndex: index,
        rotationDegrees: part.rotationDegrees + deltaDegrees,
      );
    }
    return result;
  }

  static LayoutCompositePartClipboard copy(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartSelection selection,
  ) {
    selection.validate(source);
    if (selection.isEmpty) {
      throw StateError('Select at least one part before copying.');
    }
    return LayoutCompositePartClipboard(
      source.parts.where((part) => selection.partIds.contains(part.partId)),
    );
  }

  static LayoutCompositeShapeDefinition paste(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartClipboard clipboard, {
    required List<String> newPartIds,
    double offset = 0.025,
  }) {
    source.validated();
    if (!offset.isFinite || offset < 0) {
      throw ArgumentError.value(offset, 'offset');
    }
    if (newPartIds.length != clipboard.parts.length ||
        newPartIds.any((id) => id.trim().isEmpty) ||
        newPartIds.toSet().length != newPartIds.length) {
      throw ArgumentError('Paste requires one unique nonblank part ID per clipboard item.');
    }
    final existingIds = source.parts.map((part) => part.partId).whereType<String>().toSet();
    if (newPartIds.any(existingIds.contains)) {
      throw ArgumentError('Pasted part IDs must not collide with existing parts.');
    }
    var result = source;
    for (var index = 0; index < clipboard.parts.length; index++) {
      final part = clipboard.parts[index];
      result = LayoutCompositeShapeEditing.addPart(
        result,
        LayoutShapePart(
          partId: newPartIds[index],
          shape: part.shape,
          left: part.left + offset,
          top: part.top + offset,
          width: part.width,
          height: part.height,
          rotationDegrees: part.rotationDegrees,
        ),
      );
    }
    return result;
  }

  static LayoutCompositeShapeDefinition deleteSelected(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartSelection selection,
  ) {
    selection.validate(source);
    if (selection.isEmpty) {
      throw StateError('Select at least one part before deleting.');
    }
    if (selection.length >= source.parts.length) {
      throw StateError('A composite must retain at least one part.');
    }
    final retained = source.parts
        .where((part) => !selection.partIds.contains(part.partId))
        .toList();
    return LayoutCompositeShapeDefinition(
      reference: source.reference,
      displayName: source.displayName,
      description: source.description,
      parts: retained,
    ).validated();
  }
}

/// Platform-neutral key intent. The host maps physical keys and modifier keys
/// to these commands; this package does not own focus or keyboard routing.
enum LayoutCompositePartKeyCommand {
  nudgeLeft,
  nudgeRight,
  nudgeUp,
  nudgeDown,
  rotateCounterClockwise,
  rotateClockwise,
}

abstract final class LayoutCompositePartKeyboard {
  static LayoutCompositeShapeDefinition apply(
    LayoutCompositeShapeDefinition source,
    LayoutCompositePartSelection selection,
    LayoutCompositePartKeyCommand command, {
    double nudge = 0.005,
    double rotationStepDegrees = 1,
    bool fine = false,
  }) {
    if (!nudge.isFinite || nudge <= 0 ||
        !rotationStepDegrees.isFinite || rotationStepDegrees <= 0) {
      throw ArgumentError('Keyboard increments must be finite and positive.');
    }
    final scale = fine ? 0.2 : 1.0;
    return switch (command) {
      LayoutCompositePartKeyCommand.nudgeLeft =>
        LayoutCompositePartWorkflow.moveSelected(source, selection, dx: -nudge * scale, dy: 0),
      LayoutCompositePartKeyCommand.nudgeRight =>
        LayoutCompositePartWorkflow.moveSelected(source, selection, dx: nudge * scale, dy: 0),
      LayoutCompositePartKeyCommand.nudgeUp =>
        LayoutCompositePartWorkflow.moveSelected(source, selection, dx: 0, dy: -nudge * scale),
      LayoutCompositePartKeyCommand.nudgeDown =>
        LayoutCompositePartWorkflow.moveSelected(source, selection, dx: 0, dy: nudge * scale),
      LayoutCompositePartKeyCommand.rotateCounterClockwise =>
        LayoutCompositePartWorkflow.rotateSelected(source, selection, deltaDegrees: -rotationStepDegrees * scale),
      LayoutCompositePartKeyCommand.rotateClockwise =>
        LayoutCompositePartWorkflow.rotateSelected(source, selection, deltaDegrees: rotationStepDegrees * scale),
    };
  }
}

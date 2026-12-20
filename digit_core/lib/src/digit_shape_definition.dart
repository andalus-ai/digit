import 'digit_asset_metadata.dart';

/// Geometry-neutral vector path commands in a normalized 0..1 coordinate space.
enum DigitPathOperation { moveTo, lineTo, quadraticTo, cubicTo, close }

class DigitPathCommand {
  const DigitPathCommand({
    required this.operation,
    this.x1,
    this.y1,
    this.x2,
    this.y2,
    this.x3,
    this.y3,
  });

  final DigitPathOperation operation;
  final double? x1, y1, x2, y2, x3, y3;

  void validate() {
    final coordinates = [x1, y1, x2, y2, x3, y3];
    final requiredCount = switch (operation) {
      DigitPathOperation.moveTo || DigitPathOperation.lineTo => 2,
      DigitPathOperation.quadraticTo => 4,
      DigitPathOperation.cubicTo => 6,
      DigitPathOperation.close => 0,
    };
    for (var index = 0; index < coordinates.length; index++) {
      final value = coordinates[index];
      if (index < requiredCount) {
        if (value == null || !value.isFinite || value < 0 || value > 1) {
          throw ArgumentError('Path coordinates must be finite and normalized to 0..1.');
        }
      } else if (value != null) {
        throw ArgumentError('Path command has unexpected coordinates.');
      }
    }
  }
}

/// A reusable, immutable vector shape. It contains no Flutter Path or widget.
class DigitShapeDefinition {
  DigitShapeDefinition({
    required this.reference,
    required this.displayName,
    required Iterable<DigitPathCommand> commands,
    this.description,
  }) : commands = List.unmodifiable(commands);

  final DigitAssetVersionReference reference;
  final String displayName;
  final String? description;
  final List<DigitPathCommand> commands;

  DigitShapeDefinition validated() {
    reference.validate();
    if (displayName.trim().isEmpty || commands.isEmpty ||
        commands.first.operation != DigitPathOperation.moveTo) {
      throw ArgumentError('A shape needs a name and a path beginning with moveTo.');
    }
    for (final command in commands) {
      command.validate();
    }
    return this;
  }
}

/// Places one shape inside a normalized parent template rectangle.
class DigitShapePart {
  const DigitShapePart({
    required this.shape,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.rotationDegrees = 0,
    this.partId,
  });

  /// Stable identity within the owning composite. Null is accepted only for
  /// pre-M35 in-memory/legacy definitions until normalized or encoded.
  final String? partId;
  final DigitAssetVersionReference shape;
  final double left, top, width, height;
  final double rotationDegrees;

  void validate() {
    shape.validate();
    if (partId != null && partId!.trim().isEmpty) {
      throw ArgumentError('Part IDs must be nonblank when supplied.');
    }
    if (![left, top, width, height, rotationDegrees].every((v) => v.isFinite) ||
        left < 0 || top < 0 || width <= 0 || height <= 0 ||
        left + width > 1 || top + height > 1) {
      throw ArgumentError('Shape part must fit within normalized template bounds.');
    }
  }
}

/// Reusable composite shape template. Parts reference versioned shape assets.
class DigitCompositeShapeDefinition {
  DigitCompositeShapeDefinition({
    required this.reference,
    required this.displayName,
    required Iterable<DigitShapePart> parts,
    this.description,
  }) : parts = List.unmodifiable(parts);

  final DigitAssetVersionReference reference;
  final String displayName;
  final String? description;
  final List<DigitShapePart> parts;

  DigitCompositeShapeDefinition validated() {
    reference.validate();
    if (displayName.trim().isEmpty || parts.isEmpty) {
      throw ArgumentError('A composite shape needs a name and at least one part.');
    }
    final partIds = <String>{};
    for (final part in parts) {
      part.validate();
      final id = part.partId;
      if (id != null && !partIds.add(id)) {
        throw ArgumentError('Composite part IDs must be unique.');
      }
    }
    return this;
  }

  /// Returns a definition where every part has a stable ID.
  ///
  /// Hosts should provide globally unique IDs (for example UUID/ULID). This
  /// callback is also used by legacy migrations and must be deterministic there.
  DigitCompositeShapeDefinition withStablePartIds({
    required String Function(int index, DigitShapePart part) idFactory,
  }) {
    validated();
    final used = <String>{};
    final normalized = <DigitShapePart>[];
    for (var index = 0; index < parts.length; index++) {
      final part = parts[index];
      final id = part.partId ?? idFactory(index, part);
      if (id.trim().isEmpty || !used.add(id)) {
        throw ArgumentError('Part ID factory must return unique nonblank IDs.');
      }
      normalized.add(DigitShapePart(
        partId: id,
        shape: part.shape,
        left: part.left,
        top: part.top,
        width: part.width,
        height: part.height,
        rotationDegrees: part.rotationDegrees,
      ));
    }
    return DigitCompositeShapeDefinition(
      reference: reference,
      displayName: displayName,
      description: description,
      parts: normalized,
    ).validated();
  }

  /// Deterministic fallback used only when migrating a legacy part by position.
  String legacyPartId(int index) =>
      'legacy:${reference.assetId}@${reference.version}:$index';
}


/// Backward-compatible Layout names for existing consumers.
typedef LayoutPathOperation = DigitPathOperation;
typedef LayoutPathCommand = DigitPathCommand;
typedef LayoutShapeDefinition = DigitShapeDefinition;
typedef LayoutShapePart = DigitShapePart;
typedef LayoutCompositeShapeDefinition = DigitCompositeShapeDefinition;

/// Renderer-neutral level descriptors and visibility policy for multi-level views.
///
/// These values are presentation inputs shared by plan, isometric and optional
/// 3D renderers. They are not persisted document entities; a host maps its
/// authoritative level records into these descriptors.
library;

import 'geometry/digit_rect.dart';

/// A level's stable identity, plan footprint and absolute world-space height.
///
/// [planBounds] uses the host document's existing plan coordinate convention.
/// [elevation] is the absolute world-space Z of the finished floor surface,
/// expressed in the same spatial unit as the plan coordinates.
final class DigitLevelDescriptor {
  const DigitLevelDescriptor({
    required this.id,
    required this.label,
    required this.planBounds,
    required this.elevation,
  });

  final String id;
  final String label;
  final DigitRect planBounds;
  final double elevation;

  DigitLevelDescriptor validated() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Level ID cannot be blank.');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(
        label,
        'label',
        'Level label cannot be blank.',
      );
    }
    planBounds.validated();
    if (planBounds.width <= 0 || planBounds.height <= 0) {
      throw ArgumentError('Level plan bounds must have positive extents.');
    }
    if (!elevation.isFinite) {
      throw ArgumentError.value(
        elevation,
        'elevation',
        'Level elevation must be finite.',
      );
    }
    return this;
  }
}

/// Transient level visibility shared by all perspectives.
///
/// A null [visibleLevelIds] means all declared levels are visible. An empty
/// set hides all level-scoped nodes. Nodes with no level ID are global and
/// remain visible in either case. This state must not be serialized into the
/// canonical document or create an edit-history entry.
final class DigitLevelVisibility {
  factory DigitLevelVisibility({Set<String>? visibleLevelIds}) {
    return DigitLevelVisibility._(
      visibleLevelIds == null ? null : Set.unmodifiable(visibleLevelIds),
    );
  }

  const DigitLevelVisibility._(this.visibleLevelIds);

  /// Null means all levels; an empty set means none.
  final Set<String>? visibleLevelIds;

  bool isVisible(String? levelId) =>
      levelId == null ||
      visibleLevelIds == null ||
      visibleLevelIds!.contains(levelId);

  /// Validates that the selected IDs refer to unique declared levels.
  DigitLevelVisibility validatedAgainst(
    Iterable<DigitLevelDescriptor> levels,
  ) {
    final knownIds = <String>{};
    for (final level in levels) {
      level.validated();
      if (!knownIds.add(level.id)) {
        throw ArgumentError('Duplicate level ID "${level.id}".');
      }
    }
    final visible = visibleLevelIds;
    if (visible != null && !knownIds.containsAll(visible)) {
      final unknown = visible.difference(knownIds).toList()..sort();
      throw ArgumentError('Unknown visible level IDs: ${unknown.join(', ')}.');
    }
    return this;
  }
}

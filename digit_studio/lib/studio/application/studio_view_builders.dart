import 'package:flutter/material.dart';
import 'package:alhambra_digit_core/digit_core.dart';

import '../domain/digit_schema.dart';

/// Host-provided optional 3D presentation over the current Studio layout.
///
/// The builder receives the same immutable schema and selected stable IDs as
/// the 2D/isometric canvas. Selection events are sent back to the host's
/// existing Studio controller; the renderer must not own a parallel store.
typedef Studio3DViewBuilder = Widget Function(
  BuildContext context,
  LayoutSchema schema,
  Set<String> selectedIds,
  ValueChanged<String> onNodeSelected,
);

/// Optional level-aware 3D builder. Hosts that provide level descriptors
/// should use this contract so visibility and elevation match 2D/isometric.
typedef StudioMultiLevel3DViewBuilder = Widget Function(
  BuildContext context,
  LayoutSchema schema,
  Set<String> selectedIds,
  ValueChanged<String> onNodeSelected,
  List<DigitLevelDescriptor> levels,
  Set<String>? visibleLevelIds,
  StudioElementLevelResolver? levelIdForElement,
);

/// Host-owned mapping from a Studio element's stable ID to a level ID.
typedef StudioElementLevelResolver = String? Function(String elementId);

/// Host callback invoked after Studio creates an element for an explicit level.
/// The host remains the source of truth for element-to-level membership.
typedef StudioElementCreatedInLevel = void Function(
  String elementId,
  String levelId,
);

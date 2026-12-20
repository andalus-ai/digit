import '../domain/digit_element.dart';
import '../domain/digit_schema.dart';



/// `design` = the click-and-drag Workbench. `operate` = the read-only
/// Operation Viewer.
enum StudioMode { design, operate }

/// Immutable UI-facing snapshot of the Studio. Undo/redo history lives
/// inside `StudioController`, not here — it's an implementation detail no
/// widget needs to render (single responsibility).
class StudioState {
  final LayoutSchema schema;
  final Set<String> selectedIds;
  final StudioMode mode;
  final bool snapToGrid;
  final bool canUndo;
  final bool canRedo;
  /// Null means all host-provided levels are visible; empty means none.
  final Set<String>? visibleLevelIds;

  const StudioState({
    required this.schema,
    this.selectedIds = const {},
    this.mode = StudioMode.design,
    this.snapToGrid = true,
    this.canUndo = false,
    this.canRedo = false,
    this.visibleLevelIds,
  });

  bool get hasSelection => selectedIds.isNotEmpty;

  int get selectionCount => selectedIds.length;

  /// Non-null only when exactly one element is selected.
  LayoutElement? get selectedElement => selectedIds.length == 1 ? schema.element(selectedIds.first) : null;

  List<LayoutElement> get selectedElements =>
      selectedIds.map(schema.element).whereType<LayoutElement>().toList(growable: false);

  StudioState copyWith({
    LayoutSchema? schema,
    Set<String>? selectedIds,
    StudioMode? mode,
    bool? snapToGrid,
    bool? canUndo,
    bool? canRedo,
    Set<String>? visibleLevelIds,
    bool clearVisibleLevelIds = false,
  }) {
    return StudioState(
      schema: schema ?? this.schema,
      selectedIds: selectedIds ?? this.selectedIds,
      mode: mode ?? this.mode,
      snapToGrid: snapToGrid ?? this.snapToGrid,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      visibleLevelIds: clearVisibleLevelIds
          ? null
          : (visibleLevelIds ?? this.visibleLevelIds),
    );
  }
}

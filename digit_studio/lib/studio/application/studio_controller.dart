import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/domain_preset.dart';
import '../domain/element_status.dart';
import '../domain/generators/generator_registry.dart';
import '../domain/geometry.dart';
import '../domain/digit_element.dart';
import '../domain/digit_schema.dart';
import 'repository_providers.dart';
import 'studio_state.dart';

/// Orchestrates every mutation the Studio UI can make. This is the single
/// place allowed to change [LayoutSchema]/selection — widgets never mutate
/// them directly — which keeps undo/redo, snapping, locking, id
/// generation, import/export and persistence consistent no matter which
/// widget triggered the change.
///
/// Naming convention for continuous canvas gestures (drag/resize/rotate):
/// call [beginInteraction] once when the gesture starts (captures a single
/// undo step), then call the silent/`...To`/`...By` variant on every frame
/// of the gesture (no further history writes). Discrete edits — typing a
/// number into the Inspector, a menu action, a keyboard shortcut — call
/// their plain method directly, which pushes its own history entry.
///
/// Plain `Notifier` (Riverpod 2.x), no `build_runner`/codegen involved.
class StudioController extends Notifier<StudioState> {
  static const int _maxHistory = 50;

  final List<LayoutSchema> _undoStack = [];
  final List<LayoutSchema> _redoStack = [];
  int _idCounter = 0;

  @override
  StudioState build() {
    final preset = DomainPresets.warehouse;
    return StudioState(
      schema: LayoutSchema.empty(
        domainType: preset.id,
        canvasSize: preset.defaultCanvasSize,
        gridSize: preset.defaultGridSize,
      ),
    );
  }

  // ---- Domain / lifecycle ------------------------------------------------

  void switchDomain(String domainId) {
    final preset = DomainPresets.byId(domainId);
    _apply(
      LayoutSchema.empty(
        domainType: preset.id,
        canvasSize: preset.defaultCanvasSize,
        gridSize: preset.defaultGridSize,
        name: state.schema.name,
      ),
      resetHistory: true,
    );
  }

  void clearLayout() {
    _pushHistory();
    _apply(state.schema.copyWith(elements: const [], updatedAt: DateTime.now()));
  }

  void renameLayout(String name) {
    _pushHistory();
    _apply(state.schema.copyWith(name: name, updatedAt: DateTime.now()));
  }

  // ---- Selection ----------------------------------------------------------

  /// Convenience wrapper: `select(id)` selects only [id]; `select(null)`
  /// clears the selection.
  void select(String? elementId) => elementId == null ? clearSelection() : selectOnly(elementId);

  void selectOnly(String id) => state = state.copyWith(selectedIds: {id});

  void selectMultiple(Iterable<String> ids) => state = state.copyWith(selectedIds: ids.toSet());

  void addToSelection(String id) => state = state.copyWith(selectedIds: {...state.selectedIds, id});

  void toggleSelection(String id) {
    final next = Set<String>.of(state.selectedIds);
    if (!next.remove(id)) next.add(id);
    state = state.copyWith(selectedIds: next);
  }

  void clearSelection() => state = state.copyWith(selectedIds: const {});

  void selectAll() => state = state.copyWith(selectedIds: state.schema.elements.map((e) => e.id).toSet());

  // ---- Element editing ------------------------------------------------

  /// Places a new element of [type] centered at [position] (drop from the
  /// palette). Returns the new element's id.
  String addElement(ElementTypeDef type, Point2D position, {String? parentId}) {
    _pushHistory();
    final snapped = state.snapToGrid ? position.snapped(state.schema.gridSize) : position;
    final element = LayoutElement(
      id: _nextId(type.id),
      typeId: type.id,
      label: type.label,
      position: snapped,
      size: type.defaultSize,
      status: type.defaultStatus,
      parentId: parentId,
    );
    _apply(state.schema.upsertElement(element), selectedIds: {element.id});
    return element.id;
  }

  /// Call once when a move/resize/rotate drag starts, so the whole gesture
  /// becomes a single undo step rather than one per frame.
  void beginInteraction() => _pushHistory();

  // -- move --

  void moveElement(String id, Point2D newPosition) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    final snapped = state.snapToGrid ? newPosition.snapped(state.schema.gridSize) : newPosition;
    _applySilent(state.schema.upsertElement(existing.copyWith(position: snapped)));
  }

  /// Moves every currently-selected, unlocked element by [delta] (meters).
  /// Not grid-snapped — snapping each member independently would distort
  /// the group's relative layout.
  void moveSelectedBy(Point2D delta) {
    if (state.selectedIds.isEmpty) return;
    var schema = state.schema;
    for (final id in state.selectedIds) {
      final el = schema.element(id);
      if (el == null || el.locked) continue;
      schema = schema.upsertElement(el.copyWith(position: el.position + delta));
    }
    _applySilent(schema);
  }

  void setElementPosition(String id, Point2D position) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(position: position)));
  }

  void nudgeSelected(Point2D delta) {
    if (state.selectedIds.isEmpty) return;
    _pushHistory();
    var schema = state.schema;
    for (final id in state.selectedIds) {
      final el = schema.element(id);
      if (el == null || el.locked) continue;
      schema = schema.upsertElement(el.copyWith(position: el.position + delta));
    }
    _apply(schema);
  }

  // -- resize --

  void resizeElement(String id, Size2D size) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(size: size)));
  }

  void resizeElementSilently(String id, Size2D size) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    _applySilent(state.schema.upsertElement(existing.copyWith(size: size)));
  }

  // -- rotate --

  void rotateElement(String id, double deltaDeg) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(rotationDeg: _normalizeDeg(existing.rotationDeg + deltaDeg))));
  }

  void rotateElementTo(String id, double absoluteDeg) {
    final existing = state.schema.element(id);
    if (existing == null || existing.locked) return;
    _applySilent(state.schema.upsertElement(existing.copyWith(rotationDeg: _normalizeDeg(absoluteDeg))));
  }

  double _normalizeDeg(double deg) {
    var next = deg % 360;
    if (next < 0) next += 360;
    return next;
  }

  // -- label / status / properties --

  void renameElement(String id, String label) {
    final existing = state.schema.element(id);
    if (existing == null) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(label: label)));
  }

  /// A genuine design-time edit — tracked in undo history. For live
  /// telemetry/simulation updates use [setElementStatusSilently] instead.
  void setElementStatus(String id, ElementStatus status) {
    final existing = state.schema.element(id);
    if (existing == null) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(status: status)));
  }

  /// Updates status without touching undo history. Intended for a real
  /// telemetry feed or the Operation Viewer's demo simulator — those are
  /// observations about the world, not user edits to undo.
  void setElementStatusSilently(String id, ElementStatus status) {
    final existing = state.schema.element(id);
    if (existing == null) return;
    _applySilent(state.schema.upsertElement(existing.copyWith(status: status)));
  }

  void setSelectedStatus(ElementStatus status) {
    if (state.selectedIds.isEmpty) return;
    _pushHistory();
    var schema = state.schema;
    for (final id in state.selectedIds) {
      final el = schema.element(id);
      if (el == null) continue;
      schema = schema.upsertElement(el.copyWith(status: status));
    }
    _apply(schema);
  }

  void setElementProperty(String id, String key, dynamic value) {
    final existing = state.schema.element(id);
    if (existing == null) return;
    _pushHistory();
    final props = Map<String, dynamic>.from(existing.properties)..[key] = value;
    _apply(state.schema.upsertElement(existing.copyWith(properties: props)));
  }

  // -- lock --

  void setLocked(String id, bool locked) {
    final existing = state.schema.element(id);
    if (existing == null) return;
    _pushHistory();
    _apply(state.schema.upsertElement(existing.copyWith(locked: locked)));
  }

  void toggleLockSelected() {
    if (state.selectedIds.isEmpty) return;
    _pushHistory();
    final allLocked = state.selectedElements.every((e) => e.locked);
    var schema = state.schema;
    for (final id in state.selectedIds) {
      final el = schema.element(id);
      if (el == null) continue;
      schema = schema.upsertElement(el.copyWith(locked: !allLocked));
    }
    _apply(schema);
  }

  // -- z-order (render/stacking order = element list order) --

  void bringToFront(String id) {
    final el = state.schema.element(id);
    if (el == null) return;
    _pushHistory();
    final others = state.schema.elements.where((e) => e.id != id).toList();
    _apply(state.schema.copyWith(elements: [...others, el], updatedAt: DateTime.now()));
  }

  void sendToBack(String id) {
    final el = state.schema.element(id);
    if (el == null) return;
    _pushHistory();
    final others = state.schema.elements.where((e) => e.id != id).toList();
    _apply(state.schema.copyWith(elements: [el, ...others], updatedAt: DateTime.now()));
  }

  // -- delete / duplicate --

  void removeElement(String id) {
    _pushHistory();
    _apply(state.schema.removeElement(id));
  }

  void removeSelected() {
    if (state.selectedIds.isEmpty) return;
    _pushHistory();
    var schema = state.schema;
    for (final id in state.selectedIds.toList()) {
      schema = schema.removeElement(id);
    }
    _apply(schema);
  }

  /// Duplicates every selected element together with its descendants
  /// (e.g. duplicating a rack also duplicates its bays), offset by 1m so
  /// the copies are visible, and selects the new copies.
  void duplicateSelected() {
    if (state.selectedIds.isEmpty) return;
    _pushHistory();

    var schema = state.schema;
    const offset = Point2D(1, 1);

    final toDuplicate = <LayoutElement>[];
    final seen = <String>{};
    final queue = [...state.selectedIds];
    while (queue.isNotEmpty) {
      final id = queue.removeLast();
      if (!seen.add(id)) continue;
      final el = schema.element(id);
      if (el == null) continue;
      toDuplicate.add(el);
      queue.addAll(schema.childrenOf(id).map((c) => c.id));
    }

    final idMap = <String, String>{for (final el in toDuplicate) el.id: _nextId(el.typeId)};
    final newSelection = <String>{};

    for (final original in toDuplicate) {
      final newId = idMap[original.id]!;
      final newParentId = original.parentId == null ? null : (idMap[original.parentId!] ?? original.parentId);
      final duplicate = LayoutElement(
        id: newId,
        typeId: original.typeId,
        label: original.label,
        position: original.position + offset,
        rotationDeg: original.rotationDeg,
        size: original.size,
        parentId: newParentId,
        status: original.status,
        locked: false,
        properties: Map<String, dynamic>.from(original.properties),
      );
      schema = schema.upsertElement(duplicate);
      newSelection.add(newId);
    }

    _apply(schema, selectedIds: newSelection);
  }

  // ---- Snap / mode --------------------------------------------------------

  void toggleSnap() => state = state.copyWith(snapToGrid: !state.snapToGrid);

  /// Updates transient level visibility without creating a document revision
  /// or undo entry. Null restores the all-levels default.
  void setVisibleLevelIds(Set<String>? ids) => state = state.copyWith(
        visibleLevelIds: ids == null ? null : Set.unmodifiable(ids),
        clearVisibleLevelIds: ids == null,
      );

  void setMode(StudioMode mode) => state = state.copyWith(mode: mode);

  // ---- Generation -----------------------------------------------------------

  bool get hasGeneratorForCurrentDomain => GeneratorRegistry.forDomain(state.schema.domainType) != null;

  void generate(Map<String, num> params) {
    final generator = GeneratorRegistry.forDomain(state.schema.domainType);
    if (generator == null) return;
    _pushHistory();
    _apply(generator.generate(state.schema, params));
  }

  // ---- Undo / redo -----------------------------------------------------------

  void undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(state.schema);
    final previous = _undoStack.removeLast();
    _applySilent(previous);
    _syncHistoryFlags();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(state.schema);
    final next = _redoStack.removeLast();
    _applySilent(next);
    _syncHistoryFlags();
  }

  // ---- JSON import / export --------------------------------------------------

  /// Produces the JSON schema document for the current layout (see
  /// `schema/layout-schema.schema.json` for the formal shape).
  String exportJson() => const JsonEncoder.withIndent('  ').convert(state.schema.toJson());

  void importJson(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final schema = LayoutSchema.fromJson(decoded);
    _pushHistory();
    _apply(schema);
  }

  // ---- Persistence (repository) --------------------------------------------

  /// Saves the current layout via `layoutRepositoryProvider` (in-memory by
  /// default, or a real backend if `layoutBackendConfigProvider` is
  /// overridden — see `repository_providers.dart`), then refreshes
  /// `savedLayoutsProvider`.
  Future<void> saveToRepository() async {
    final repository = ref.read(layoutRepositoryProvider);
    await repository.save(state.schema);
    ref.invalidate(savedLayoutsProvider);
  }

  Future<void> loadFromRepository(String id) async {
    final repository = ref.read(layoutRepositoryProvider);
    final schema = await repository.find(id);
    if (schema == null) return;
    _pushHistory();
    _apply(schema, resetHistory: true);
  }

  Future<void> deleteFromRepository(String id) async {
    final repository = ref.read(layoutRepositoryProvider);
    await repository.delete(id);
    ref.invalidate(savedLayoutsProvider);
  }

  // ---- internals ----------------------------------------------------------

  String _nextId(String typeId) {
    _idCounter++;
    return '$typeId-${_idCounter.toString().padLeft(4, '0')}';
  }

  void _pushHistory() {
    _undoStack.add(state.schema);
    if (_undoStack.length > _maxHistory) _undoStack.removeAt(0);
    _redoStack.clear();
    _syncHistoryFlags();
  }

  /// Applies [schema] and, unless [selectedIds] is given, keeps the
  /// current selection — but always pruned to ids that still exist in
  /// [schema]. That single pruning step is what keeps selection valid
  /// after *any* schema mutation (including cascade-deletes) without every
  /// call site having to remember to clean it up itself.
  void _apply(LayoutSchema schema, {Set<String>? selectedIds, bool resetHistory = false}) {
    if (resetHistory) {
      _undoStack.clear();
      _redoStack.clear();
    }
    final requested = selectedIds ?? state.selectedIds;
    final valid = requested.where((id) => schema.element(id) != null).toSet();
    state = state.copyWith(
      schema: schema,
      selectedIds: valid,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void _applySilent(LayoutSchema schema, {Set<String>? selectedIds}) {
    final requested = selectedIds ?? state.selectedIds;
    final valid = requested.where((id) => schema.element(id) != null).toSet();
    state = state.copyWith(schema: schema, selectedIds: valid);
  }

  void _syncHistoryFlags() {
    state = state.copyWith(canUndo: _undoStack.isNotEmpty, canRedo: _redoStack.isNotEmpty);
  }
}

final studioControllerProvider = NotifierProvider<StudioController, StudioState>(StudioController.new);

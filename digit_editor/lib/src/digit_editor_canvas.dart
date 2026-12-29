import 'dart:math' as math;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_core/digit_editor_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'layout_component_registry.dart';
import 'layout_resolved_image_snapshot.dart';
import 'layout_rotation_change.dart';
import 'layout_rotation_handle.dart';

/// Selects who owns document undo/redo for a shared editor canvas.
enum DigitEditorHistoryMode { selfManaged, hostControlled }

/// Backward-compatible name for the editor history policy.
typedef LayoutEditorHistoryMode = DigitEditorHistoryMode;

/// A domain-neutral, touch-friendly 2D layout canvas.
class LayoutEditorCanvas extends StatefulWidget {
  const LayoutEditorCanvas({
    required this.document,
    required this.onDocumentChanged,
    this.selectedNodeIds = const [],
    this.onSelectionChanged,
    this.historyMode = DigitEditorHistoryMode.selfManaged,
    this.gridSize,
    this.snapToGrid = true,
    this.showGrid = true,
    this.backgroundColor = const Color(0xFFF7F8FA),
    this.nodeColor = const Color(0xFFE2E8F0),
    this.selectionColor = const Color(0xFF2563EB),
    this.registry,
    this.canvasBackground,
    this.resolvedImages,
    this.initialScale = 1,
    this.minScale = 0.1,
    this.initialTranslation = Offset.zero,
    this.enableAlignmentSnapping = true,
    this.alignmentSnapThreshold = 8,
    this.createEditorId,
    this.canUndo = false,
    this.canRedo = false,
    this.onUndoRequested,
    this.onRedoRequested,
    this.enableKeyboardShortcuts = true,
    this.rotationDegrees = 0,
    this.rotationSnapSettings = const LayoutRotationSnapSettings(),
    this.onRotationPreviewChanged,
    this.onRotationCommitted,
    this.onCustomGestureStart,
    this.onCustomGestureUpdate,
    this.onCustomGestureEnd,
    this.onCustomGestureCancel,
    super.key,
  });

  final LayoutDocument document;
  final ValueChanged<LayoutDocument> onDocumentChanged;
  final List<String> selectedNodeIds;
  final ValueChanged<List<String>>? onSelectionChanged;
  /// Self-managed keeps the legacy local undo stack; host-controlled emits
  /// completed document operations without creating a competing history.
  final DigitEditorHistoryMode historyMode;
  final double? gridSize;
  /// Applies grid snapping to geometry gestures independently of grid painting.
  final bool snapToGrid;
  final bool showGrid;
  final Color backgroundColor;
  final Color nodeColor;
  final Color selectionColor;
  final LayoutComponentRegistry? registry;
  /// Optional floor/canvas background, painted synchronously before nodes.
  final LayoutCanvasBackground? canvasBackground;
  /// Host-owned decoded images for exact immutable asset versions.
  final LayoutResolvedImageSnapshot? resolvedImages;
  final double initialScale;
  final double minScale;
  final Offset initialTranslation;
  final bool enableAlignmentSnapping;
  final double alignmentSnapThreshold;
  /// Host-supplied stable ID factory for duplicate nodes and editor groups.
  final String Function(String prefix)? createEditorId;
  /// Host history availability; used only in [DigitEditorHistoryMode.hostControlled].
  final bool canUndo;
  final bool canRedo;
  /// Requests a host-owned undo/redo operation in controlled mode.
  final VoidCallback? onUndoRequested;
  final VoidCallback? onRedoRequested;
  /// Disables canvas-local key commands when an embedding host owns routing.
  final bool enableKeyboardShortcuts;
  /// Current shared rotation angle for the selected set, supplied by the host.
  final double rotationDegrees;
  final LayoutRotationSnapSettings rotationSnapSettings;
  /// Receives transient rotation drafts; do not persist each preview frame.
  final ValueChanged<LayoutRotationChange>? onRotationPreviewChanged;
  /// Receives one completed rotation transaction; host owns persistence/history.
  final ValueChanged<LayoutRotationChange>? onRotationCommitted;
  /// Optional extension-owned gesture capture, evaluated before node move/resize.
  final bool Function(LayoutDocument document, List<String> selectedNodeIds, LayoutPoint worldPointer)? onCustomGestureStart;
  /// Receives world-space pointer updates while an extension gesture is active.
  final ValueChanged<LayoutPoint>? onCustomGestureUpdate;
  /// Called once when an extension gesture completes.
  final VoidCallback? onCustomGestureEnd;
  /// Called when an extension gesture is cancelled.
  final VoidCallback? onCustomGestureCancel;

  @override
  State<LayoutEditorCanvas> createState() => _LayoutEditorCanvasState();
}

class _LayoutEditorCanvasState extends State<LayoutEditorCanvas> {
  late LayoutDocument _document;
  LayoutDocumentHistory? _history;
  late EditorSelection _selection;
  late LayoutViewport _viewport;
  LayoutGesture? _gesture;
  Offset? _gestureOrigin;
  LayoutViewport? _viewportAtGestureStart;
  LayoutResizeHandle? _activeResizeHandle;
  bool _activeRotation = false;
  bool _activeCustomGesture = false;
  Offset? _rotationCenter;
  Offset? _rotationStartPointer;
  double _rotationStartDegrees = 0;
  double _rotationPreviewDegrees = 0;
  static const double _resizeHitRadius = 22;
  static const double _minimumGroupBounds = 16;
  bool _tapHandledByScale = false;
  bool _groupResizeInProgress = false;
  List<LayoutAlignmentGuide> _alignmentGuides = const [];
  static const _alignmentSnapper = LayoutAlignmentSnapper();
  int _generatedIdCounter = 0;

  String _newEditorId(String prefix) => widget.createEditorId?.call(prefix) ??
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_generatedIdCounter++}';

  @override
  void initState() {
    super.initState();
    _resetFromWidget();
  }

  @override
  void didUpdateWidget(covariant LayoutEditorCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final documentChanged =
        oldWidget.document != widget.document ||
        oldWidget.document.revision != widget.document.revision ||
        oldWidget.document.id != widget.document.id;
    final historyModeChanged = oldWidget.historyMode != widget.historyMode;
    if (historyModeChanged ||
        (documentChanged && !identical(widget.document, _document))) {
      _resetFromWidget();
    } else if (oldWidget.initialScale != widget.initialScale ||
        oldWidget.minScale != widget.minScale ||
        oldWidget.initialTranslation != widget.initialTranslation) {
      _viewport = _initialViewport();
      _gesture = null;
      _gestureOrigin = null;
      _viewportAtGestureStart = null;
    }
    if (oldWidget.rotationDegrees != widget.rotationDegrees && !_activeRotation) {
      _rotationPreviewDegrees = widget.rotationDegrees;
      _rotationStartDegrees = widget.rotationDegrees;
    }
    if (oldWidget.selectedNodeIds != widget.selectedNodeIds) {
      _selection = EditorSelection(widget.selectedNodeIds);
    }
  }

  void _resetFromWidget() {
    _document = widget.document;
    _history = widget.historyMode == DigitEditorHistoryMode.selfManaged
        ? LayoutDocumentHistory(_document)
        : null;
    _selection = EditorSelection(widget.selectedNodeIds);
    _rotationPreviewDegrees = widget.rotationDegrees;
    _rotationStartDegrees = widget.rotationDegrees;
    _viewport = _initialViewport();
    _gesture = null;
    _groupResizeInProgress = false;
  }

  LayoutViewport _initialViewport() => LayoutViewport(
    translation: LayoutPoint(
      widget.initialTranslation.dx,
      widget.initialTranslation.dy,
    ),
    scale: widget.initialScale,
    minScale: widget.minScale,
  );

  String? _nodeAt(Offset screenPosition) {
    final world = _viewport.screenToWorld(
      LayoutPoint(screenPosition.dx, screenPosition.dy),
    );
    for (final node in _document.nodes.reversed) {
      if (!node.isVisible || node.isLocked) continue;
      final pivot = Offset(
        node.geometry.left + node.geometry.width * node.transform.pivotX,
        node.geometry.top + node.geometry.height * node.transform.pivotY,
      );
      final radians = -(node.transform.rotationDegrees % 360) * math.pi / 180;
      final dx = world.x - pivot.dx;
      final dy = world.y - pivot.dy;
      final local = LayoutPoint(
        pivot.dx + dx * math.cos(radians) - dy * math.sin(radians),
        pivot.dy + dx * math.sin(radians) + dy * math.cos(radians),
      );
      if (node.geometry.contains(local)) return node.id;
    }
    return null;
  }

  bool get _extendSelection => HardwareKeyboard.instance.isShiftPressed;

  void _selectNodeById(String nodeId) {
    final node = _document.nodeById(nodeId);
    if (node == null || !node.isVisible || node.isLocked) return;
    setState(() => _selection = EditorSelection([nodeId]));
    widget.onSelectionChanged?.call(_selection.nodeIds);
  }

  void _selectAt(Offset screenPosition) {
    final hit = _nodeAt(screenPosition);
    setState(() {
      if (hit == null) {
        _selection = EditorSelection.empty();
      } else if (_extendSelection) {
        _selection = _selection.toggle(hit);
      } else {
        _selection = EditorSelection([hit]);
      }
    });
    widget.onSelectionChanged?.call(_selection.nodeIds);
  }

  List<Widget> _buildNodeSemantics() {
    return [
      for (final node in _document.nodes)
        if (node.isVisible) _buildNodeSemanticTarget(node),
    ];
  }

  Widget _buildNodeSemanticTarget(LayoutNode node) {
    final screenCorners = node.transformedCorners.map((point) => Offset(
      _viewport.translation.x + point.x * _viewport.scale,
      _viewport.translation.y + point.y * _viewport.scale,
    ));
    final xs = screenCorners.map((point) => point.dx).toList(growable: false);
    final ys = screenCorners.map((point) => point.dy).toList(growable: false);
    final left = xs.reduce((a, b) => a < b ? a : b);
    final right = xs.reduce((a, b) => a > b ? a : b);
    final top = ys.reduce((a, b) => a < b ? a : b);
    final bottom = ys.reduce((a, b) => a > b ? a : b);
    const minimumTargetSize = 44.0;
    final width = math.max(right - left, minimumTargetSize).toDouble();
    final height = math.max(bottom - top, minimumTargetSize).toDouble();
    final centerX = (left + right) / 2;
    final centerY = (top + bottom) / 2;
    final selected = _selection.contains(node.id);
    final locked = node.isLocked;
    final title = node.name?.trim().isNotEmpty == true
        ? node.name!.trim()
        : node.kind;
    return Positioned(
      left: centerX - width / 2,
      top: centerY - height / 2,
      width: width,
      height: height,
      child: Semantics(
        container: true,
        button: !locked,
        enabled: !locked,
        selected: selected,
        label: '${title}, ${node.id}',
        value: locked ? 'Locked' : node.kind,
        onTap: locked ? null : () => _selectNodeById(node.id),
        child: const SizedBox.expand(),
      ),
    );
  }

  Offset? _rotationHandleCenter() {
    if (_selection.isEmpty || widget.onRotationCommitted == null) return null;
    final bounds = _selection.boundsIn(_document);
    if (bounds == null) return null;
    final worldX = bounds.right + 28 / _viewport.scale;
    final worldY = bounds.top + bounds.height / 2;
    return Offset(
      _viewport.translation.x + worldX * _viewport.scale,
      _viewport.translation.y + worldY * _viewport.scale,
    );
  }

  Offset? _selectionCenterScreen() {
    final bounds = _selection.boundsIn(_document);
    if (bounds == null) return null;
    final worldX = bounds.left + bounds.width / 2;
    final worldY = bounds.top + bounds.height / 2;
    return Offset(
      _viewport.translation.x + worldX * _viewport.scale,
      _viewport.translation.y + worldY * _viewport.scale,
    );
  }

  bool _isRotationHandleHit(Offset position) {
    final center = _rotationHandleCenter();
    return center != null && (position - center).distance <= 22;
  }

  LayoutResizeHandle? _resizeHandleAt(Offset screenPosition) {
    if (_selection.isEmpty) return null;
    final world = _viewport.screenToWorld(
      LayoutPoint(screenPosition.dx, screenPosition.dy),
    );
    final radius = _resizeHitRadius / _viewport.scale;
    final corners = <LayoutResizeHandle, LayoutPoint>{};
    if (_selection.nodeIds.length == 1) {
      final node = _document.nodeById(_selection.nodeIds.single);
      if (node == null) return null;
      final points = node.transformedCorners;
      corners[LayoutResizeHandle.topLeft] = points[0];
      corners[LayoutResizeHandle.topRight] = points[1];
      corners[LayoutResizeHandle.bottomRight] = points[2];
      corners[LayoutResizeHandle.bottomLeft] = points[3];
    } else {
      final bounds = _selection.boundsIn(_document);
      if (bounds == null) return null;
      corners[LayoutResizeHandle.topLeft] = LayoutPoint(bounds.left, bounds.top);
      corners[LayoutResizeHandle.topRight] = LayoutPoint(bounds.right, bounds.top);
      corners[LayoutResizeHandle.bottomRight] = LayoutPoint(bounds.right, bounds.bottom);
      corners[LayoutResizeHandle.bottomLeft] = LayoutPoint(bounds.left, bounds.bottom);
    }
    for (final entry in corners.entries) {
      if ((world.x - entry.value.x).abs() <= radius &&
          (world.y - entry.value.y).abs() <= radius) {
        return entry.key;
      }
    }
    return null;
  }

  void _startGesture(ScaleStartDetails details) {
    _alignmentGuides = const [];
    _gestureOrigin = details.localFocalPoint;
    _viewportAtGestureStart = _viewport;
    _activeRotation = _isRotationHandleHit(details.localFocalPoint);
    if (_activeRotation) {
      _rotationCenter = _selectionCenterScreen();
      _rotationStartPointer = details.localFocalPoint;
      _rotationStartDegrees = widget.rotationDegrees;
      _rotationPreviewDegrees = widget.rotationDegrees;
      _gesture = null;
      _activeResizeHandle = null;
      _tapHandledByScale = true;
      return;
    }
    final worldPointer = _viewport.screenToWorld(LayoutPoint(
      details.localFocalPoint.dx, details.localFocalPoint.dy,
    ));
    _activeCustomGesture = widget.onCustomGestureStart?.call(
      _document, _selection.nodeIds, worldPointer,
    ) ?? false;
    if (_activeCustomGesture) {
      _gesture = null;
      _activeResizeHandle = null;
      _tapHandledByScale = true;
      return;
    }
    _activeResizeHandle = _resizeHandleAt(details.localFocalPoint);
    _groupResizeInProgress =
        _activeResizeHandle != null && _selection.isMultiple;
    if (_activeResizeHandle != null) {
      _tapHandledByScale = true;
      _gesture = LayoutGesture.move(
        document: _document,
        selection: _selection,
        snapSettings: LayoutSnapSettings(
          gridSize: widget.snapToGrid ? widget.gridSize : null,
        ),
      );
      return;
    }
    final hit = _nodeAt(details.localFocalPoint);
    if (hit == null) {
      _gesture = null;
      _tapHandledByScale = false;
      return;
    }
    if (_extendSelection) {
      setState(() => _selection = _selection.toggle(hit));
      widget.onSelectionChanged?.call(_selection.nodeIds);
      _tapHandledByScale = true;
      if (!_selection.contains(hit)) {
        _gesture = null;
        return;
      }
    } else if (!_selection.contains(hit)) {
      setState(() => _selection = EditorSelection([hit]));
      widget.onSelectionChanged?.call(_selection.nodeIds);
    }
    _tapHandledByScale = true;
    _gesture = LayoutGesture.move(
      document: _document,
      selection: _selection,
      snapSettings: LayoutSnapSettings(
          gridSize: widget.snapToGrid ? widget.gridSize : null,
        ),
    );
  }

  LayoutRect _groupResizeTarget(
    LayoutRect original,
    LayoutResizeHandle handle,
    double deltaX,
    double deltaY,
  ) {
    var left = original.left;
    var top = original.top;
    var right = original.right;
    var bottom = original.bottom;
    final movesLeft = handle == LayoutResizeHandle.topLeft ||
        handle == LayoutResizeHandle.bottomLeft;
    final movesTop = handle == LayoutResizeHandle.topLeft ||
        handle == LayoutResizeHandle.topRight;
    if (movesLeft) {
      left = (left + deltaX)
          .clamp(double.negativeInfinity, right - _minimumGroupBounds)
          .toDouble();
    } else {
      right = (right + deltaX)
          .clamp(left + _minimumGroupBounds, double.infinity)
          .toDouble();
    }
    if (movesTop) {
      top = (top + deltaY)
          .clamp(double.negativeInfinity, bottom - _minimumGroupBounds)
          .toDouble();
    } else {
      bottom = (bottom + deltaY)
          .clamp(top + _minimumGroupBounds, double.infinity)
          .toDouble();
    }
    return LayoutRect(
      left: left,
      top: top,
      width: right - left,
      height: bottom - top,
    ).validated();
  }

  void _updateGesture(ScaleUpdateDetails details) {
    final origin = _gestureOrigin;
    final startViewport = _viewportAtGestureStart;
    if (origin == null || startViewport == null) return;

    if (details.pointerCount > 1) {
      if (_activeCustomGesture) {
        widget.onCustomGestureCancel?.call();
        _activeCustomGesture = false;
      }
      setState(() {
        _viewport = startViewport.zoomAt(
          startViewport.scale * details.scale,
          LayoutPoint(details.localFocalPoint.dx, details.localFocalPoint.dy),
        );
      });
      return;
    }

    if (_activeCustomGesture) {
      widget.onCustomGestureUpdate?.call(startViewport.screenToWorld(LayoutPoint(
        details.localFocalPoint.dx, details.localFocalPoint.dy,
      )));
      return;
    }
    final dx = details.localFocalPoint.dx - origin.dx;
    final dy = details.localFocalPoint.dy - origin.dy;
    if (_activeRotation && _rotationCenter != null && _rotationStartPointer != null) {
      final next = layoutRotationFromPointer(
        center: _rotationCenter!,
        startPointer: _rotationStartPointer!,
        currentPointer: details.localFocalPoint,
        startDegrees: _rotationStartDegrees,
        snapSettings: widget.rotationSnapSettings,
      );
      _rotationPreviewDegrees = next;
      widget.onRotationPreviewChanged?.call(LayoutRotationChange(
        nodeIds: _selection.nodeIds,
        baseRevision: _document.revision,
        startDegrees: _rotationStartDegrees,
        endDegrees: next,
        isPreview: true,
      ));
      setState(() {});
      return;
    }
    final gesture = _gesture;
    if (gesture != null && _activeResizeHandle != null) {
      if (_groupResizeInProgress) {
        final originalBounds = EditorSelection(gesture.nodeIds)
            .boundsIn(gesture.base)!;
        final target = _groupResizeTarget(
          originalBounds,
          _activeResizeHandle!,
          dx / startViewport.scale,
          dy / startViewport.scale,
        );
        final draft = LayoutArrange.resizeGroup(
          gesture.base,
          gesture.nodeIds,
          target,
          constraints: const LayoutGroupResizeConstraints(
            minNodeWidth: 1,
            minNodeHeight: 1,
          ),
        );
        setState(() => _document = draft);
      } else {
        final nodeId = gesture.nodeIds.single;
        final original = gesture.base.nodeById(nodeId)!.geometry;
        final node = gesture.base.nodeById(nodeId)!;
        final radians = -node.transform.rotationDegrees * math.pi / 180;
        final worldDx = dx / startViewport.scale;
        final worldDy = dy / startViewport.scale;
        final localDx = worldDx * math.cos(radians) - worldDy * math.sin(radians);
        final localDy = worldDx * math.sin(radians) + worldDy * math.cos(radians);
        final resized = resizeLayoutRect(
          original: original,
          handle: _activeResizeHandle!,
          deltaX: localDx,
          deltaY: localDy,
          snapSettings: LayoutSnapSettings(
            gridSize: widget.snapToGrid ? widget.gridSize : null,
          ),
        );
        final draft = gesture.updateResize(nodeId, resized);
        setState(() => _document = draft);
      }
    } else if (gesture != null) {
      final rawDelta = LayoutPoint(
        dx / startViewport.scale,
        dy / startViewport.scale,
      );
      final gridDelta = LayoutSnapSettings(
        gridSize: widget.snapToGrid ? widget.gridSize : null,
      )
          .snapPoint(rawDelta);
      final alignment = widget.enableAlignmentSnapping
          ? _alignmentSnapper.snapMove(
              document: gesture.base,
              selection: _selection,
              proposedDelta: gridDelta,
              threshold: widget.alignmentSnapThreshold,
            )
          : LayoutAlignmentResult(delta: gridDelta);
      final draft = gesture.updateMove(alignment.delta.x, alignment.delta.y);
      setState(() {
        _document = draft;
        _alignmentGuides = alignment.guides;
      });
    } else {
      setState(() {
        _viewport = startViewport.panBy(LayoutPoint(dx, dy));
      });
    }
  }

  void _adjustRotationBy(double delta) {
    if (widget.onRotationCommitted == null || _selection.isEmpty) return;
    final next = normalizeLayoutRotation(widget.rotationDegrees + delta);
    final change = LayoutRotationChange(
      nodeIds: _selection.nodeIds,
      baseRevision: _document.revision,
      startDegrees: widget.rotationDegrees,
      endDegrees: next,
      isPreview: false,
    );
    if (!change.isNoOp) widget.onRotationCommitted!(change);
  }

  void _finishGesture(ScaleEndDetails details) {
    if (_activeCustomGesture) widget.onCustomGestureEnd?.call();
    if (_activeRotation) {
      final change = LayoutRotationChange(
        nodeIds: _selection.nodeIds,
        baseRevision: _document.revision,
        startDegrees: _rotationStartDegrees,
        endDegrees: _rotationPreviewDegrees,
        isPreview: false,
      );
      if (!change.isNoOp) widget.onRotationCommitted?.call(change);
    }
    final gesture = _gesture;
    if (gesture != null && !gesture.isFinished) {
      final gestureResult = gesture.finish();
      final committed = _groupResizeInProgress ? _document : gestureResult;
      final baseRevision = gesture.base.revision;
      if (committed.revision > baseRevision) {
        final history = _history;
        if (history != null) {
          if (committed.revision > history.current.revision) {
            history.commit(committed);
            _document = history.current;
          }
        } else {
          _document = committed;
        }
        // A gesture preview is never emitted. The host receives one completed
        // immutable document update when the pointer transaction ends.
        widget.onDocumentChanged(_document);
      }
    }
    setState(() {
      _gesture = null;
      _gestureOrigin = null;
      _viewportAtGestureStart = null;
      _activeResizeHandle = null;
      _activeRotation = false;
      _activeCustomGesture = false;
      _rotationCenter = null;
      _rotationStartPointer = null;
      _groupResizeInProgress = false;
      _alignmentGuides = const [];
    });
  }

  void _commitDocumentOperation(LayoutDocument next) {
    if (next.revision <= _document.revision) return;
    final history = _history;
    setState(() {
      if (history != null) {
        history.commit(next);
        _document = history.current;
      } else {
        _document = next;
      }
    });
    widget.onDocumentChanged(_document);
  }

  void _moveSelectionBy(double dx, double dy) {
    if (_selection.isEmpty) return;
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final id in _selection.nodeIds) {
      final node = _document.nodeById(id);
      if (node == null || !node.isVisible || node.isLocked) continue;
      patches[id] = LayoutNodeTransformPatch(
        geometry: LayoutRect(
          left: node.geometry.left + dx,
          top: node.geometry.top + dy,
          width: node.geometry.width,
          height: node.geometry.height,
        ),
      );
    }
    if (patches.isNotEmpty) {
      _commitDocumentOperation(_document.transformNodes(patches));
    }
  }

  void _resizeSelectionBy(double dx, double dy) {
    if (_selection.isEmpty) return;
    final patches = <String, LayoutNodeTransformPatch>{};
    for (final id in _selection.nodeIds) {
      final node = _document.nodeById(id);
      if (node == null || !node.isVisible || node.isLocked) continue;
      final width = (node.geometry.width + dx)
          .clamp(1.0, double.infinity)
          .toDouble();
      final height = (node.geometry.height + dy)
          .clamp(1.0, double.infinity)
          .toDouble();
      if (width == node.geometry.width && height == node.geometry.height) {
        continue;
      }
      patches[id] = LayoutNodeTransformPatch(
        geometry: LayoutRect(
          left: node.geometry.left,
          top: node.geometry.top,
          width: width,
          height: height,
        ),
      );
    }
    if (patches.isNotEmpty) {
      _commitDocumentOperation(_document.transformNodes(patches));
    }
  }

  void _align(LayoutAlignmentCommand command) {
    _commitDocumentOperation(LayoutArrange.align(_document, _selection.nodeIds, command));
  }

  void _distribute(LayoutDistributionAxis axis) {
    _commitDocumentOperation(LayoutArrange.distribute(_document, _selection.nodeIds, axis));
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enableKeyboardShortcuts) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final command = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (command) {
      if (event.logicalKey == LogicalKeyboardKey.keyZ ||
          event.logicalKey == LogicalKeyboardKey.keyY) {
        if (_history == null) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.keyZ) {
          _undo();
        } else {
          _redo();
        }
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyD) {
        _duplicateSelection();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyG &&
          HardwareKeyboard.instance.isShiftPressed) {
        _ungroupSelection();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyG) {
        _groupSelection();
        return KeyEventResult.handled;
      }
      if (HardwareKeyboard.instance.isShiftPressed && _selection.isMultiple) {
        switch (event.logicalKey) {
          case LogicalKeyboardKey.keyL:
            _align(LayoutAlignmentCommand.left);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyC:
            _align(LayoutAlignmentCommand.horizontalCenter);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyR:
            _align(LayoutAlignmentCommand.right);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyT:
            _align(LayoutAlignmentCommand.top);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyM:
            _align(LayoutAlignmentCommand.verticalCenter);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyB:
            _align(LayoutAlignmentCommand.bottom);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyH:
            _distribute(LayoutDistributionAxis.horizontal);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyV:
            _distribute(LayoutDistributionAxis.vertical);
            return KeyEventResult.handled;
          default:
            break;
        }
      }
    }
    if (!command && !_selection.isEmpty) {
      final step = HardwareKeyboard.instance.isShiftPressed ? 10.0 : 1.0;
      final key = event.logicalKey;
      if (HardwareKeyboard.instance.isAltPressed) {
        switch (key) {
          case LogicalKeyboardKey.arrowLeft:
            _resizeSelectionBy(-step, 0);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowRight:
            _resizeSelectionBy(step, 0);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowUp:
            _resizeSelectionBy(0, -step);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowDown:
            _resizeSelectionBy(0, step);
            return KeyEventResult.handled;
        }
      } else {
        switch (key) {
          case LogicalKeyboardKey.arrowLeft:
            _moveSelectionBy(-step, 0);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowRight:
            _moveSelectionBy(step, 0);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowUp:
            _moveSelectionBy(0, -step);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowDown:
            _moveSelectionBy(0, step);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyQ:
            _adjustRotationBy(-5);
            return KeyEventResult.handled;
          case LogicalKeyboardKey.keyE:
            _adjustRotationBy(5);
            return KeyEventResult.handled;
        }
      }
    }
    if (!_selection.isEmpty &&
        (event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace)) {
      _deleteSelection();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _undo() {
    final history = _history;
    if (history == null || !history.canUndo) return;
    setState(() {
      _document = history.undo();
      _selection = EditorSelection(_selection.nodeIds.where(
        (id) => _document.nodeById(id) != null,
      ));
    });
    widget.onDocumentChanged(_document);
    widget.onSelectionChanged?.call(_selection.nodeIds);
  }

  void _redo() {
    final history = _history;
    if (history == null || !history.canRedo) return;
    setState(() {
      _document = history.redo();
      _selection = EditorSelection(_selection.nodeIds.where(
        (id) => _document.nodeById(id) != null,
      ));
    });
    widget.onDocumentChanged(_document);
    widget.onSelectionChanged?.call(_selection.nodeIds);
  }

  void _deleteSelection() {
    if (_selection.isEmpty) return;
    final ids = [..._selection.nodeIds];
    _commitDocumentOperation(_document.removeNodes(ids));
    setState(() => _selection = EditorSelection.empty());
    widget.onSelectionChanged?.call(const []);
  }

  void _duplicateSelection() {
    if (_selection.isEmpty) return;
    final ids = <String, String>{
      for (final id in _selection.nodeIds) id: _newEditorId('node'),
    };
    final next = _document.duplicateNodes(ids);
    _commitDocumentOperation(next);
    setState(() => _selection = EditorSelection(ids.values));
    widget.onSelectionChanged?.call(_selection.nodeIds);
  }

  void _groupSelection() {
    if (!_selection.isMultiple) return;
    final next = _document.groupNodes(
      _selection.nodeIds,
      groupId: _newEditorId('group'),
    );
    _commitDocumentOperation(next);
  }

  void _ungroupSelection() {
    final groupIds = _document.nodes
        .where((node) => _selection.contains(node.id) && node.groupId != null)
        .map((node) => node.groupId!)
        .toSet();
    if (groupIds.isEmpty) return;
    final next = _document.ungroupGroups(groupIds);
    _commitDocumentOperation(next);
  }

  Future<void> _renameSelected() async {
    if (_selection.nodeIds.length != 1) return;
    final node = _document.nodeById(_selection.nodeIds.single);
    if (node == null) return;
    final controller = TextEditingController(text: node.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename object'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Object name'),
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    _commitDocumentOperation(_document.renameNode(node.id, name.trim()));
  }

  Widget _buildObjectToolbar() {
    final selectedGroupIds = _document.nodes
        .where((node) => _selection.contains(node.id) && node.groupId != null)
        .map((node) => node.groupId!)
        .toSet();
    final history = _history;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (history != null) ...[
            IconButton(
              tooltip: 'Undo',
              onPressed: history.canUndo ? _undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'Redo',
              onPressed: history.canRedo ? _redo : null,
              icon: const Icon(Icons.redo),
            ),
            const VerticalDivider(width: 1),
          ],
          IconButton(
            tooltip: 'Rename object',
            onPressed: _selection.nodeIds.length == 1 ? _renameSelected : null,
            icon: const Icon(Icons.drive_file_rename_outline),
          ),
          IconButton(
            tooltip: 'Duplicate object',
            onPressed: _selection.isEmpty ? null : _duplicateSelection,
            icon: const Icon(Icons.copy_outlined),
          ),
          IconButton(
            tooltip: 'Delete object',
            onPressed: _selection.isEmpty ? null : _deleteSelection,
            icon: const Icon(Icons.delete_outline),
          ),
          IconButton(
            tooltip: 'Group objects',
            onPressed: _selection.isMultiple ? _groupSelection : null,
            icon: const Icon(Icons.folder_outlined),
          ),
          IconButton(
            tooltip: 'Ungroup objects',
            onPressed: selectedGroupIds.isEmpty ? null : _ungroupSelection,
            icon: const Icon(Icons.folder_off_outlined),
          ),
          if (!_selection.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('${_selection.nodeIds.length} selected'),
            ),
        ],
      ),
    );
  }

  void _toggleVisibility(String nodeId) {
    final node = _document.nodeById(nodeId);
    if (node == null) return;
    final next = _document.updateNode(node.copyWith(isVisible: !node.isVisible));
    if (node.isVisible && _selection.contains(nodeId)) {
      setState(() => _selection = EditorSelection(_selection.nodeIds.where((id) => id != nodeId)));
      widget.onSelectionChanged?.call(_selection.nodeIds);
    }
    _commitDocumentOperation(next);
  }

  void _toggleLock(String nodeId) {
    final node = _document.nodeById(nodeId);
    if (node == null) return;
    final next = _document.updateNode(node.copyWith(isLocked: !node.isLocked));
    if (!node.isLocked && _selection.contains(nodeId)) {
      setState(() => _selection = EditorSelection(_selection.nodeIds.where((id) => id != nodeId)));
      widget.onSelectionChanged?.call(_selection.nodeIds);
    }
    _commitDocumentOperation(next);
  }

  void _reorderLayer(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;
    final ordered = [..._document.nodes];
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    _commitDocumentOperation(
      _document.reorderNodes(ordered.map((node) => node.id).toList()),
    );
  }

  Widget _buildLayersPanel() {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return SizedBox(
      width: compact ? 168 : 224,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Text('Layers', style: Theme.of(context).textTheme.titleSmall),
            ),
            const Divider(height: 1),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: _document.nodes.length,
                onReorder: _reorderLayer,
                itemBuilder: (context, index) {
                  final node = _document.nodes[index];
                  final selected = _selection.contains(node.id);
                  return ListTile(
                    key: ValueKey(node.id),
                    dense: true,
                    selected: selected,
                    title: Text(node.name ?? node.kind, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(node.groupId == null ? node.id : '${node.id} · Grouped', maxLines: 1, overflow: TextOverflow.ellipsis),
                    leading: Icon(
                      node.isLocked ? Icons.lock_outline : Icons.drag_indicator,
                      size: 18,
                    ),
                    trailing: SizedBox(
                      width: 80,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            tooltip: node.isVisible ? 'Hide layer' : 'Show layer',
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            onPressed: () => _toggleVisibility(node.id),
                            icon: Icon(node.isVisible ? Icons.visibility : Icons.visibility_off),
                          ),
                          IconButton(
                            tooltip: node.isLocked ? 'Unlock layer' : 'Lock layer',
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            onPressed: () => _toggleLock(node.id),
                            icon: Icon(node.isLocked ? Icons.lock : Icons.lock_open),
                          ),
                        ],
                      ),
                    ),
                    onTap: node.isVisible && !node.isLocked
                        ? () {
                            setState(() => _selection = EditorSelection([node.id]));
                            widget.onSelectionChanged?.call(_selection.nodeIds);
                          }
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArrangeToolbar() {
    Widget command(String label, VoidCallback onPressed) => TextButton(
      onPressed: onPressed,
      child: Text(label),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            command('Align left', () => _align(LayoutAlignmentCommand.left)),
            command('Center H', () =>
                _align(LayoutAlignmentCommand.horizontalCenter)),
            command('Align right', () => _align(LayoutAlignmentCommand.right)),
            command('Align top', () => _align(LayoutAlignmentCommand.top)),
            command('Center V', () =>
                _align(LayoutAlignmentCommand.verticalCenter)),
            command('Align bottom', () =>
                _align(LayoutAlignmentCommand.bottom)),
            const VerticalDivider(width: 1),
            command('Distribute H', () =>
                _distribute(LayoutDistributionAxis.horizontal)),
            command('Distribute V', () =>
                _distribute(LayoutDistributionAxis.vertical)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Column(
        children: [
          _buildObjectToolbar(),
          if (_selection.isMultiple) _buildArrangeToolbar(),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: 'Layout editor canvas. Tap an item to select it. Drag to '
                        'move. Drag empty space to pan. Use two fingers to zoom. '
                        'With multiple items selected, drag a corner handle to '
                        'resize the group.',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        if (_tapHandledByScale) {
                          _tapHandledByScale = false;
                        } else {
                          _selectAt(details.localPosition);
                        }
                      },
                      onScaleStart: _startGesture,
                      onScaleUpdate: _updateGesture,
                      onScaleEnd: _finishGesture,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(
                            painter: _LayoutCanvasPainter(
                              document: _document,
                              viewport: _viewport,
                              selectedNodeIds: _selection.nodeIds.toSet(),
                              backgroundColor: widget.backgroundColor,
                              nodeColor: widget.nodeColor,
                              selectionColor: widget.selectionColor,
                              gridSize: widget.showGrid ? widget.gridSize : null,
                              registry: widget.registry,
                              canvasBackground: widget.canvasBackground,
                              resolvedImages: widget.resolvedImages,
                              alignmentGuides: _alignmentGuides,
                              rotationHandleCenter: _rotationHandleCenter(),
                              rotationBaseDegrees: _rotationStartDegrees,
                              rotationPreviewDegrees: _rotationPreviewDegrees,
                            ),
                            child: const SizedBox.expand(),
                          ),
                          ..._buildNodeSemantics(),
                          if (_rotationHandleCenter() case final center?)
                            Positioned(
                              left: center.dx - 22,
                              top: center.dy - 22,
                              child: Semantics(
                                container: true,
                                button: true,
                                label: 'Rotate selection',
                                value: '${widget.rotationDegrees.toStringAsFixed(1)} degrees',
                                increasedValue: '${(widget.rotationDegrees + 1).toStringAsFixed(1)} degrees',
                                decreasedValue: '${(widget.rotationDegrees - 1).toStringAsFixed(1)} degrees',
                                onIncrease: () => _adjustRotationBy(1),
                                onDecrease: () => _adjustRotationBy(-1),
                                child: const SizedBox(width: 44, height: 44),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                _buildLayersPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutCanvasPainter extends CustomPainter {
  const _LayoutCanvasPainter({
    required this.document,
    required this.viewport,
    required this.selectedNodeIds,
    required this.backgroundColor,
    required this.nodeColor,
    required this.selectionColor,
    required this.gridSize,
    required this.registry,
    required this.canvasBackground,
    required this.resolvedImages,
    required this.alignmentGuides,
    required this.rotationHandleCenter,
    required this.rotationBaseDegrees,
    required this.rotationPreviewDegrees,
  });

  final LayoutDocument document;
  final LayoutViewport viewport;
  final Set<String> selectedNodeIds;
  final Color backgroundColor;
  final Color nodeColor;
  final Color selectionColor;
  final double? gridSize;
  final LayoutComponentRegistry? registry;
  final LayoutCanvasBackground? canvasBackground;
  final LayoutResolvedImageSnapshot? resolvedImages;
  final List<LayoutAlignmentGuide> alignmentGuides;
  final Offset? rotationHandleCenter;
  final double rotationBaseDegrees;
  final double rotationPreviewDegrees;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(backgroundColor, BlendMode.src);
    if (canvasBackground != null && resolvedImages != null) {
      LayoutCanvasBackgroundPainter.paint(
        canvas, Offset.zero & size, canvasBackground!, resolvedImages!,
      );
    }
    if (gridSize != null && gridSize! > 0) _paintGrid(canvas, size);
    canvas.save();
    canvas.translate(viewport.translation.x, viewport.translation.y);
    canvas.scale(viewport.scale);
    for (final node in document.nodes) {
      if (!node.isVisible) continue;
      final rect = Rect.fromLTWH(
        node.geometry.left,
        node.geometry.top,
        node.geometry.width,
        node.geometry.height,
      );
      final selected = selectedNodeIds.contains(node.id);
      final previewDelta = selectedNodeIds.contains(node.id)
          ? rotationPreviewDegrees - rotationBaseDegrees
          : 0.0;
      final rotation = ((node.transform.rotationDegrees + previewDelta) % 360) *
          math.pi / 180;
      final pivot = Offset(
        rect.left + rect.width * node.transform.pivotX,
        rect.top + rect.height * node.transform.pivotY,
      );
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(rotation);
      canvas.translate(-pivot.dx, -pivot.dy);
      final renderer = registry?.rendererFor(node.kind);
      if (renderer != null) {
        renderer.paint(canvas, rect, node, selected, viewport.scale);
      } else {
        _paintFallbackNode(canvas, rect, node, selected);
      }
      canvas.restore();
    }
    _paintAlignmentGuides(canvas);
    if (selectedNodeIds.isNotEmpty) _paintSelectionBounds(canvas);
    _paintRotationHandle(canvas);
    canvas.restore();
  }

  void _paintSelectionBounds(Canvas canvas) {
    final bounds = EditorSelection(selectedNodeIds).boundsIn(document);
    if (bounds == null) return;
    final outline = Paint()
      ..color = selectionColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 / viewport.scale;
    final handleSize = 8 / viewport.scale;
    final handlePaint = Paint()..color = selectionColor;
    List<Offset> corners;
    if (selectedNodeIds.length == 1) {
      final node = document.nodeById(selectedNodeIds.single);
      if (node == null) return;
      corners = node.transformedCorners
          .map((point) => Offset(point.x, point.y))
          .toList(growable: false);
      final path = Path()..moveTo(corners.first.dx, corners.first.dy);
      for (final corner in corners.skip(1)) {
        path.lineTo(corner.dx, corner.dy);
      }
      path.close();
      canvas.drawPath(path, outline);
    } else {
      final rect = Rect.fromLTWH(
        bounds.left, bounds.top, bounds.width, bounds.height,
      );
      canvas.drawRect(rect, outline);
      corners = [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft];
    }
    for (final corner in corners) {
      canvas.drawRect(
        Rect.fromCenter(center: corner, width: handleSize, height: handleSize),
        handlePaint,
      );
    }
  }

  void _paintRotationHandle(Canvas canvas) {
    final screenCenter = rotationHandleCenter;
    if (screenCenter == null) return;
    final worldCenter = Offset(
      (screenCenter.dx - viewport.translation.x) / viewport.scale,
      (screenCenter.dy - viewport.translation.y) / viewport.scale,
    );
    final bounds = EditorSelection(selectedNodeIds).boundsIn(document);
    if (bounds == null) return;
    final anchor = Offset(bounds.right, bounds.top + bounds.height / 2);
    final linePaint = Paint()
      ..color = selectionColor
      ..strokeWidth = 1.5 / viewport.scale;
    canvas.drawLine(anchor, worldCenter, linePaint);
    canvas.drawCircle(worldCenter, 11 / viewport.scale,
      Paint()..color = selectionColor);
    canvas.drawCircle(worldCenter, 7 / viewport.scale,
      Paint()..color = const Color(0xFFFFFFFF));
    final icon = TextPainter(
      text: TextSpan(
        text: '↻',
        style: TextStyle(
          color: selectionColor,
          fontSize: 15 / viewport.scale,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    icon.paint(canvas, worldCenter - Offset(icon.width / 2, icon.height / 2));
  }

  void _paintAlignmentGuides(Canvas canvas) {
    if (alignmentGuides.isEmpty) return;
    final paint = Paint()
      ..color = selectionColor.withValues(alpha: 0.8)
      ..strokeWidth = 1.2 / viewport.scale
      ..style = PaintingStyle.stroke;
    for (final guide in alignmentGuides) {
      if (guide.axis == LayoutAlignmentAxis.vertical) {
        canvas.drawLine(
          Offset(guide.position, guide.start),
          Offset(guide.position, guide.end),
          paint,
        );
      } else {
        canvas.drawLine(
          Offset(guide.start, guide.position),
          Offset(guide.end, guide.position),
          paint,
        );
      }
    }
  }

  void _paintFallbackNode(
    Canvas canvas,
    Rect rect,
    LayoutNode node,
    bool selected,
  ) {
    canvas.drawRect(rect, Paint()..color = nodeColor);
    canvas.drawRect(
      rect,
      Paint()
        ..color = selected ? selectionColor : const Color(0xFF94A3B8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (selected ? 2 : 1) / viewport.scale,
    );
    final label = TextPainter(
      text: TextSpan(
        text: node.kind,
        style: TextStyle(
          color: const Color(0xFF1E293B),
          fontSize: 11 / viewport.scale,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: rect.width);
    label.paint(
      canvas,
      Offset(rect.left + 4 / viewport.scale, rect.top + 4 / viewport.scale),
    );
  }

  void _paintGrid(Canvas canvas, Size size) {
    final step = gridSize! * viewport.scale;
    if (step < 4) return;
    final paint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 0.5;
    final startX = viewport.translation.x % step;
    final startY = viewport.translation.y % step;
    for (var x = startX; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = startY; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutCanvasPainter oldDelegate) =>
      oldDelegate.document != document ||
      oldDelegate.viewport != viewport ||
      oldDelegate.selectedNodeIds != selectedNodeIds ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.nodeColor != nodeColor ||
      oldDelegate.selectionColor != selectionColor ||
      oldDelegate.gridSize != gridSize ||
      oldDelegate.registry != registry ||
      oldDelegate.canvasBackground != canvasBackground ||
      oldDelegate.resolvedImages != resolvedImages ||
      oldDelegate.alignmentGuides != alignmentGuides ||
      oldDelegate.rotationHandleCenter != rotationHandleCenter ||
      oldDelegate.rotationBaseDegrees != rotationBaseDegrees ||
      oldDelegate.rotationPreviewDegrees != rotationPreviewDegrees;
}

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:alhambra_digit_core/digit_core.dart';

import '../../application/studio_controller.dart';
import '../../application/studio_state.dart';
import '../../application/studio_view_builders.dart';
import '../../domain/domain_preset.dart';
import '../../domain/digit_isometric_element_geometry.dart';
import '../../domain/geometry.dart';
import '../../domain/layout_element.dart';
import '../../domain/layout_schema.dart';
import 'element_view.dart';

/// One meter of layout maps to this many logical pixels at zoom = 1.
const double kPixelsPerMeter = 20;

/// The interactive design/operation surface.
///
/// Design mode supports: pan (drag empty space), zoom (scroll wheel or the
/// toolbar's zoom buttons), drag-and-drop placement from the palette,
/// click-drag / resize / rotate for existing elements (via [ElementView] /
/// `InteractiveBox`), shift-click to add to selection, shift-drag on empty
/// space for marquee (rubber-band) multi-select, right-click for a context
/// menu, and lightweight alignment guides while dragging a single element
/// with snap-to-grid off.
///
/// Exposes an imperative API (`zoomIn`/`zoomOut`/`resetView`) via a
/// `GlobalKey<LayoutCanvasState>` so the toolbar can control the viewport
/// without pan/zoom becoming part of `StudioState` — they're ephemeral
/// view concerns, not digital-twin data.
class LayoutCanvas extends ConsumerStatefulWidget {
  const LayoutCanvas({
    super.key,
    this.scene3DBuilder,
    this.multiLevelScene3DBuilder,
    this.levels = const [],
    this.levelIdForElement,
  });

  /// Optional host-supplied 3D view. Kept as an injected builder so the
  /// lightweight Studio package never depends on a 3D renderer.
  final Studio3DViewBuilder? scene3DBuilder;
  final StudioMultiLevel3DViewBuilder? multiLevelScene3DBuilder;
  final List<DigitLevelDescriptor> levels;
  final StudioElementLevelResolver? levelIdForElement;

  @override
  ConsumerState<LayoutCanvas> createState() => LayoutCanvasState();
}

class LayoutCanvasState extends ConsumerState<LayoutCanvas> {
  DigitViewMode _viewMode = DigitViewMode.plan2D;

  DigitViewMode get viewMode => _viewMode;

  /// Changes only the presentation projection; it never mutates the layout.
  void setViewMode(DigitViewMode mode) {
    if (mode == DigitViewMode.scene3D &&
        widget.scene3DBuilder == null &&
        widget.multiLevelScene3DBuilder == null) return;
    if (_viewMode == mode) return;
    setState(() => _viewMode = mode);
  }
  final GlobalKey _contentKey = GlobalKey();
  Offset _panOffset = Offset.zero;
  double _zoom = 1.0;

  Offset? _marqueeStart;
  Offset? _marqueeCurrent;

  List<double> _verticalGuides = const [];
  List<double> _horizontalGuides = const [];

  static const double _minZoom = 0.2;
  static const double _maxZoom = 4.0;
  static const double _alignmentThresholdPx = 5;

  void zoomIn() => setState(() => _zoom = (_zoom * 1.2).clamp(_minZoom, _maxZoom).toDouble());

  void zoomOut() => setState(() => _zoom = (_zoom / 1.2).clamp(_minZoom, _maxZoom).toDouble());

  void resetView() => setState(() {
        _zoom = 1.0;
        _panOffset = Offset.zero;
      });

  Offset? _globalToCanvasPixels(Offset global) {
    final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.globalToLocal(global);
  }

  void _handleIsometricTap(
    Offset globalPosition, {
    required LayoutSchema schema,
    required List<LayoutElement> visibleElements,
    required List<DigitLevelDescriptor> visibleLevels,
    required Map<String, DigitLevelDescriptor> levelsById,
    required Map<String, String?> levelIdByElement,
  }) {
    final canvasPosition = _globalToCanvasPixels(globalPosition);
    if (canvasPosition == null) return;

    final scene = _buildIsometricSceneGeometry(
      schema: schema,
      elements: visibleElements,
      levels: visibleLevels,
      hasLevelDescriptors: widget.levels.isNotEmpty,
      elevationForElement: (id) =>
          levelsById[levelIdByElement[id]]?.elevation ?? 0,
    );
    if (scene.boundsPoints.isEmpty) {
      ref.read(studioControllerProvider.notifier).clearSelection();
      return;
    }
    final transform = DigitIsometricViewportTransform.fit(
      points: scene.boundsPoints,
      width: schema.canvasSize.width * kPixelsPerMeter,
      height: schema.canvasSize.depth * kPixelsPerMeter,
    );
    final projected = transform.viewportToProjected(
      canvasPosition.dx,
      canvasPosition.dy,
    );
    final selectedId = hitTestIsometricElements(
      scene.boxes.map((box) => box.geometry),
      projected,
    );
    final controller = ref.read(studioControllerProvider.notifier);
    if (selectedId == null) {
      controller.clearSelection();
    } else if (HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      controller.toggleSelection(selectedId);
    } else {
      controller.selectOnly(selectedId);
    }
  }

  void _clearGuides() {
    if (_verticalGuides.isNotEmpty || _horizontalGuides.isNotEmpty) {
      setState(() {
        _verticalGuides = const [];
        _horizontalGuides = const [];
      });
    }
  }

  /// Nudges [candidate] (meters) toward nearby element centers when close
  /// enough, and records the guide lines to draw. Only used for single-
  /// element drags while snap-to-grid is off, so the two snapping systems
  /// never fight each other.
  Point2D _applyAlignmentGuides(Point2D candidate, List<LayoutElement> others) {
    final candidatePx = Offset(candidate.x * kPixelsPerMeter, candidate.y * kPixelsPerMeter);
    var snappedX = candidatePx.dx;
    var snappedY = candidatePx.dy;
    final vGuides = <double>[];
    final hGuides = <double>[];

    for (final other in others) {
      final otherPx = Offset(other.position.x * kPixelsPerMeter, other.position.y * kPixelsPerMeter);
      if ((candidatePx.dx - otherPx.dx).abs() <= _alignmentThresholdPx) {
        snappedX = otherPx.dx;
        vGuides.add(otherPx.dx);
      }
      if ((candidatePx.dy - otherPx.dy).abs() <= _alignmentThresholdPx) {
        snappedY = otherPx.dy;
        hGuides.add(otherPx.dy);
      }
    }

    setState(() {
      _verticalGuides = vGuides;
      _horizontalGuides = hGuides;
    });

    return Point2D(snappedX / kPixelsPerMeter, snappedY / kPixelsPerMeter);
  }

  void _finishMarqueeSelection() {
    if (_marqueeStart == null || _marqueeCurrent == null) return;
    final schema = ref.read(studioControllerProvider).schema;
    final rect = Rect.fromPoints(_marqueeStart!, _marqueeCurrent!);
    final hits = <String>{};
    for (final element in schema.elements.where((element) =>
        DigitLevelVisibility(visibleLevelIds: ref.read(studioControllerProvider).visibleLevelIds)
            .isVisible(widget.levelIdForElement?.call(element.id)))) {
      final elementRect = Rect.fromCenter(
        center: Offset(element.position.x * kPixelsPerMeter, element.position.y * kPixelsPerMeter),
        width: element.size.width * kPixelsPerMeter,
        height: element.size.depth * kPixelsPerMeter,
      );
      if (rect.overlaps(elementRect)) hits.add(element.id);
    }
    ref.read(studioControllerProvider.notifier).selectMultiple(hits);
  }

  Future<void> _showElementContextMenu(BuildContext context, Offset globalPosition, LayoutElement element) async {
    final controller = ref.read(studioControllerProvider.notifier);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final position = RelativeRect.fromLTRB(
      globalPosition.dx,
      globalPosition.dy,
      overlay.size.width - globalPosition.dx,
      overlay.size.height - globalPosition.dy,
    );

    final result = await showMenu<String>(
      context: context,
      position: position,
      items: [
        const PopupMenuItem(value: 'duplicate', child: ListTile(leading: Icon(Icons.copy_outlined), title: Text('Duplicate'))),
        const PopupMenuItem(value: 'front', child: ListTile(leading: Icon(Icons.flip_to_front_outlined), title: Text('Bring to front'))),
        const PopupMenuItem(value: 'back', child: ListTile(leading: Icon(Icons.flip_to_back_outlined), title: Text('Send to back'))),
        PopupMenuItem(
          value: 'lock',
          child: ListTile(
            leading: Icon(element.locked ? Icons.lock_open_outlined : Icons.lock_outline),
            title: Text(element.locked ? 'Unlock' : 'Lock'),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete'))),
      ],
    );

    switch (result) {
      case 'duplicate':
        controller.selectOnly(element.id);
        controller.duplicateSelected();
        break;
      case 'front':
        controller.bringToFront(element.id);
        break;
      case 'back':
        controller.sendToBack(element.id);
        break;
      case 'lock':
        controller.setLocked(element.id, !element.locked);
        break;
      case 'delete':
        controller.removeElement(element.id);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(studioControllerProvider);
    final schema = state.schema;
    final isDesign = state.mode == StudioMode.design;
    final controller = ref.read(studioControllerProvider.notifier);
    final guideColor = Theme.of(context).colorScheme.error;
    final levelVisibility = widget.levels.isEmpty
        ? DigitLevelVisibility()
        : DigitLevelVisibility(
            visibleLevelIds: state.visibleLevelIds,
          ).validatedAgainst(widget.levels);
    final levelsById = {for (final level in widget.levels) level.id: level};
    final levelIdByElement = <String, String?>{};
    for (final element in schema.elements) {
      final levelId = widget.levelIdForElement?.call(element.id);
      if (levelId != null && !levelsById.containsKey(levelId)) {
        throw ArgumentError(
          'Element ${element.id} references unknown level "$levelId".',
        );
      }
      levelIdByElement[element.id] = levelId;
    }
    final visibleElements = schema.elements.where((element) =>
      levelVisibility.isVisible(levelIdByElement[element.id]),
    ).toList(growable: false);
    final visibleLevels = widget.levels.where(
      (level) => levelVisibility.isVisible(level.id),
    ).toList(growable: false);

    _IsometricLayoutPainter? isometricPainter;
    final content = _viewMode == DigitViewMode.scene3D &&
            (widget.multiLevelScene3DBuilder != null || widget.scene3DBuilder != null)
        ? (widget.multiLevelScene3DBuilder != null
            ? widget.multiLevelScene3DBuilder!(
            context,
            schema,
            state.selectedIds,
            (id) => controller.selectOnly(id),
            widget.levels,
            widget.levels.isEmpty ? null : state.visibleLevelIds,
            widget.levelIdForElement,
          )
            : widget.scene3DBuilder!(
                context,
                schema,
                state.selectedIds,
                (id) => controller.selectOnly(id),
              ))
        : Transform(
      transform: Matrix4.identity()
        ..translate(_panOffset.dx, _panOffset.dy)
        ..scale(_zoom),
      child: SizedBox(
        key: _contentKey,
        width: schema.canvasSize.width * kPixelsPerMeter,
        height: schema.canvasSize.depth * kPixelsPerMeter,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (_viewMode == DigitViewMode.isometric)
              Positioned.fill(
                child: CustomPaint(
                  painter: isometricPainter = _IsometricLayoutPainter(
                    schema: schema.copyWith(elements: visibleElements),
                    selectedIds: state.selectedIds,
                    elevationForElement: (id) =>
                        levelsById[levelIdByElement[id]]?.elevation ?? 0,
                    levels: visibleLevels,
                    hasLevelDescriptors: widget.levels.isNotEmpty,
                    surfaceColor: Theme.of(context).colorScheme.surfaceContainerLowest,
                    outlineColor: Theme.of(context).colorScheme.outline,
                    primaryColor: Theme.of(context).colorScheme.primary,
                  ),
                ),
              )
            else ...[
            Positioned.fill(
              child: CustomPaint(
                painter: _GridPainter(gridSize: schema.gridSize * kPixelsPerMeter, color: Theme.of(context).dividerColor),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.outline)),
              ),
            ),
            for (final level in visibleLevels)
              Positioned(
                left: level.planBounds.left * kPixelsPerMeter,
                top: level.planBounds.top * kPixelsPerMeter,
                width: level.planBounds.width * kPixelsPerMeter,
                height: level.planBounds.height * kPixelsPerMeter,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline.withOpacity(0.7),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            for (final element in visibleElements)
              ElementView(
                key: ValueKey(element.id),
                element: element,
                pixelsPerMeter: kPixelsPerMeter,
                selected: state.selectedIds.contains(element.id),
                readOnly: !isDesign,
                mode: state.mode,
                onTap: () {
                  if (HardwareKeyboard.instance.isShiftPressed) {
                    controller.toggleSelection(element.id);
                  } else {
                    controller.selectOnly(element.id);
                  }
                },
                onSecondaryTapUp:
                    isDesign ? (globalPosition) => _showElementContextMenu(context, globalPosition, element) : null,
                onMoveStart: isDesign
                    ? () {
                        final current = ref.read(studioControllerProvider);
                        final isGroupMember = current.selectedIds.length > 1 && current.selectedIds.contains(element.id);
                        if (!isGroupMember) controller.selectOnly(element.id);
                        controller.beginInteraction();
                      }
                    : null,
                onMoveUpdate: isDesign
                    ? (delta) {
                        final current = ref.read(studioControllerProvider);
                        final deltaM = Point2D(delta.dx / kPixelsPerMeter, delta.dy / kPixelsPerMeter);
                        final isGroupMember = current.selectedIds.length > 1 && current.selectedIds.contains(element.id);
                        if (isGroupMember) {
                          controller.moveSelectedBy(deltaM);
                          return;
                        }
                        final latest = current.schema.element(element.id);
                        if (latest == null) return;
                        var next = latest.position + deltaM;
                        if (!current.snapToGrid) {
                          final others = current.schema.elements.where((e) => e.id != element.id).toList();
                          next = _applyAlignmentGuides(next, others);
                        }
                        controller.moveElement(element.id, next);
                      }
                    : null,
                onMoveEnd: isDesign ? _clearGuides : null,
                onResizeStart: isDesign ? controller.beginInteraction : null,
                onResizeUpdate: isDesign
                    ? (w, h) => controller.resizeElementSilently(element.id, Size2D(w, h))
                    : null,
                onRotateStart: isDesign ? controller.beginInteraction : null,
                onRotateUpdate: isDesign ? (deg) => controller.rotateElementTo(element.id, deg) : null,
              ),
            if (_marqueeStart != null && _marqueeCurrent != null)
              Positioned.fromRect(
                rect: Rect.fromPoints(_marqueeStart!, _marqueeCurrent!),
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                      border: Border.all(color: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                ),
              ),
            for (final x in _verticalGuides)
              Positioned(
                left: x,
                top: 0,
                bottom: 0,
                child: IgnorePointer(child: Container(width: 1, color: guideColor)),
              ),
            for (final y in _horizontalGuides)
              Positioned(
                top: y,
                left: 0,
                right: 0,
                child: IgnorePointer(child: Container(height: 1, color: guideColor)),
              ),
            ],
          ],
        ),
      ),
    );

    // Let the 3D renderer own its pointer arena, orbit gestures and wheel
    // zoom. The 2D canvas pan recognizer must not compete with its controls.
    if (_viewMode == DigitViewMode.scene3D) {
      return ClipRect(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          child: content,
        ),
      );
    }

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          setState(() {
            final factor = event.scrollDelta.dy > 0 ? 0.9 : 1.1;
            _zoom = (_zoom * factor).clamp(_minZoom, _maxZoom).toDouble();
          });
        }
      },
      child: ClipRect(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (details) {
              if (_viewMode == DigitViewMode.plan2D &&
                  isDesign &&
                  HardwareKeyboard.instance.isShiftPressed) {
                final local = _globalToCanvasPixels(details.globalPosition);
                setState(() {
                  _marqueeStart = local;
                  _marqueeCurrent = local;
                });
              }
            },
            onPanUpdate: (details) {
              if (_marqueeStart != null) {
                final local = _globalToCanvasPixels(details.globalPosition);
                setState(() => _marqueeCurrent = local);
              } else {
                setState(() => _panOffset += details.delta);
              }
            },
            onPanEnd: (_) {
              if (_marqueeStart != null) _finishMarqueeSelection();
              setState(() {
                _marqueeStart = null;
                _marqueeCurrent = null;
              });
            },
            onTapUp: (details) {
              if (_viewMode == DigitViewMode.isometric) {
                final local = _globalToCanvasPixels(details.globalPosition);
                final painter = isometricPainter;
                final canvasSize = Size(
                  schema.canvasSize.width * kPixelsPerMeter,
                  schema.canvasSize.depth * kPixelsPerMeter,
                );
                final id = local == null || painter == null
                    ? null
                    : painter.hitTestElement(local, canvasSize);
                if (id == null) {
                  controller.clearSelection();
                } else {
                  controller.selectOnly(id);
                }
              } else {
                controller.clearSelection();
              }
            },
            child: DragTarget<ElementTypeDef>(
              onWillAcceptWithDetails: (_) => isDesign,
              onAcceptWithDetails: (details) {
                final local = _globalToCanvasPixels(details.offset);
                if (local == null) return;
                controller.addElement(details.data, Point2D(local.dx / kPixelsPerMeter, local.dy / kPixelsPerMeter));
              },
              builder: (context, candidateData, rejectedData) => content,
            ),
          ),
        ),
      ),
    );
  }
}


typedef _IsometricBox = ({
  LayoutElement element,
  DigitIsometricElementGeometry geometry,
});

class _IsometricSceneGeometry {
  const _IsometricSceneGeometry({
    required this.projection,
    required this.boxes,
    required this.boundsPoints,
  });

  final DigitIsometricProjection projection;
  final List<_IsometricBox> boxes;
  final List<DigitProjectedPoint> boundsPoints;
}

_IsometricSceneGeometry _buildIsometricSceneGeometry({
  required LayoutSchema schema,
  required List<LayoutElement> elements,
  required List<DigitLevelDescriptor> levels,
  required bool hasLevelDescriptors,
  required double Function(String elementId) elevationForElement,
}) {
  final projection = DigitIsometricProjection();
  final boxes = elements.map((element) {
    final geometry = DigitIsometricElementGeometry.fromElement(
      element,
      projection: projection,
      elevation: elevationForElement(element.id),
    );
    return (element: element, geometry: geometry);
  }).toList(growable: false);
  final boundsPoints = <DigitProjectedPoint>[
    for (final box in boxes) ...box.geometry.bottom,
    for (final box in boxes) ...box.geometry.top,
    if (!hasLevelDescriptors) ...[
      projection.project(x: 0, y: 0),
      projection.project(x: schema.canvasSize.width, y: 0),
      projection.project(
        x: schema.canvasSize.width,
        y: schema.canvasSize.depth,
      ),
      projection.project(x: 0, y: schema.canvasSize.depth),
    ],
    for (final level in levels) ...[
      projection.project(
        x: level.planBounds.left,
        y: level.planBounds.top,
        elevation: level.elevation,
      ),
      projection.project(
        x: level.planBounds.right,
        y: level.planBounds.top,
        elevation: level.elevation,
      ),
      projection.project(
        x: level.planBounds.right,
        y: level.planBounds.bottom,
        elevation: level.elevation,
      ),
      projection.project(
        x: level.planBounds.left,
        y: level.planBounds.bottom,
        elevation: level.elevation,
      ),
    ],
  ];
  return _IsometricSceneGeometry(
    projection: projection,
    boxes: boxes,
    boundsPoints: List.unmodifiable(boundsPoints),
  );
}

/// Lightweight, read-only axonometric preview over the existing Studio layout.
/// Height is a presentation hint from properties['height']; absent values use
/// a small illustrative extrusion and never modify or serialize the document.
class _IsometricLayoutPainter extends CustomPainter {
  const _IsometricLayoutPainter({
    required this.schema,
    required this.selectedIds,
    required this.elevationForElement,
    required this.levels,
    required this.hasLevelDescriptors,
    required this.surfaceColor,
    required this.outlineColor,
    required this.primaryColor,
  });

  final LayoutSchema schema;
  final Set<String> selectedIds;
  final double Function(String elementId) elevationForElement;
  final List<DigitLevelDescriptor> levels;
  final bool hasLevelDescriptors;
  final Color surfaceColor;
  final Color outlineColor;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(surfaceColor, BlendMode.src);
    final scene = _buildIsometricSceneGeometry(
      schema: schema,
      elements: schema.elements,
      levels: levels,
      hasLevelDescriptors: hasLevelDescriptors,
      elevationForElement: elevationForElement,
    );
    final projection = scene.projection;
    final boxes = scene.boxes;
    if (scene.boundsPoints.isEmpty) return;
    final transform = DigitIsometricViewportTransform.fit(
      points: scene.boundsPoints,
      width: size.width,
      height: size.height,
    );
    Offset point(DigitProjectedPoint value) {
      final mapped = transform.projectedToViewport(value);
      return Offset(mapped.x, mapped.y);
    }
    Path polygon(List<DigitProjectedPoint> points) => Path()
      ..moveTo(point(points.first).dx, point(points.first).dy)
      ..addPolygon(points.skip(1).map(point).toList(growable: false), true)
      ..close();

    final floorBounds = !hasLevelDescriptors
        ? [
            DigitRect(
              left: 0,
              top: 0,
              width: schema.canvasSize.width,
              height: schema.canvasSize.depth,
            ),
          ]
        : levels.map((level) => level.planBounds).toList(growable: false);
    final floorElevations = !hasLevelDescriptors
        ? const [0.0]
        : levels.map((level) => level.elevation).toList(growable: false);
    final floorPaint = Paint()
      ..color = outlineColor.withOpacity(0.08)
      ..style = PaintingStyle.fill;
    final floorBorder = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var index = 0; index < floorBounds.length; index++) {
      final bounds = floorBounds[index];
      final elevation = floorElevations[index];
      final floor = <DigitProjectedPoint>[
        projection.project(
          x: bounds.left,
          y: bounds.top,
          elevation: elevation,
        ),
        projection.project(
          x: bounds.right,
          y: bounds.top,
          elevation: elevation,
        ),
        projection.project(
          x: bounds.right,
          y: bounds.bottom,
          elevation: elevation,
        ),
        projection.project(
          x: bounds.left,
          y: bounds.bottom,
          elevation: elevation,
        ),
      ];
      canvas.drawPath(polygon(floor), floorPaint);
      canvas.drawPath(polygon(floor), floorBorder);
    }

    for (final box in boxes) {
      final selected = selectedIds.contains(box.element.id);
      final color = selected ? primaryColor : primaryColor.withOpacity(0.58);
      final sideA = Path()
        ..moveTo(point(box.geometry.bottom[0]).dx, point(box.geometry.bottom[0]).dy)
        ..lineTo(point(box.geometry.bottom[1]).dx, point(box.geometry.bottom[1]).dy)
        ..lineTo(point(box.geometry.top[1]).dx, point(box.geometry.top[1]).dy)
        ..lineTo(point(box.geometry.top[0]).dx, point(box.geometry.top[0]).dy)
        ..close();
      final sideB = Path()
        ..moveTo(point(box.geometry.bottom[1]).dx, point(box.geometry.bottom[1]).dy)
        ..lineTo(point(box.geometry.bottom[2]).dx, point(box.geometry.bottom[2]).dy)
        ..lineTo(point(box.geometry.top[2]).dx, point(box.geometry.top[2]).dy)
        ..lineTo(point(box.geometry.top[1]).dx, point(box.geometry.top[1]).dy)
        ..close();
      final sidePaint = Paint()..color = color.withOpacity(selected ? 0.72 : 0.42);
      canvas.drawPath(sideA, sidePaint);
      canvas.drawPath(sideB, sidePaint..color = color.withOpacity(selected ? 0.52 : 0.28));
      canvas.drawPath(
        polygon(box.geometry.top),
        Paint()..color = color.withOpacity(selected ? 0.95 : 0.72),
      );
      final edge = Paint()
        ..color = selected ? primaryColor : outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2 : 1;
      canvas.drawPath(polygon(box.geometry.top), edge);
      canvas.drawLine(point(box.geometry.bottom[0]), point(box.geometry.top[0]), edge);
      canvas.drawLine(point(box.geometry.bottom[1]), point(box.geometry.top[1]), edge);
      canvas.drawLine(point(box.geometry.bottom[2]), point(box.geometry.top[2]), edge);
      canvas.drawLine(point(box.geometry.bottom[3]), point(box.geometry.top[3]), edge);
    }
  }

  /// Resolves a tap against the same fitted projection used by [paint].
  ///
  /// Only visible element faces are selectable; floor outlines remain
  /// presentation-only. Reverse paint order gives deterministic topmost hits.
  String? hitTestElement(Offset position, Size size) {
    final projection = DigitIsometricProjection();
    final all = <DigitProjectedPoint>[];
    final facesById = <String, List<List<DigitProjectedPoint>>>{};

    for (final element in schema.elements) {
      const previewHeight = 0.6;
      final x = element.position.x;
      final y = element.position.y;
      final w = element.size.width;
      final d = element.size.depth;
      final centerX = x + w / 2;
      final centerY = y + d / 2;
      final radians = element.rotationDeg * math.pi / 180;
      final cosine = math.cos(radians);
      final sine = math.sin(radians);
      final corners = <(double, double)>[
        (x, y),
        (x + w, y),
        (x + w, y + d),
        (x, y + d),
      ].map((corner) {
        final dx = corner.$1 - centerX;
        final dy = corner.$2 - centerY;
        return (
          centerX + dx * cosine - dy * sine,
          centerY + dx * sine + dy * cosine,
        );
      }).toList(growable: false);
      final elevation = elevationForElement(element.id);
      final bottom = corners
          .map((corner) => projection.project(
                x: corner.$1,
                y: corner.$2,
                elevation: elevation,
              ))
          .toList(growable: false);
      final top = corners
          .map((corner) => projection.project(
                x: corner.$1,
                y: corner.$2,
                elevation: elevation + previewHeight,
              ))
          .toList(growable: false);
      all.addAll(bottom);
      all.addAll(top);
      facesById[element.id] = [
        top,
        [bottom[0], bottom[1], top[1], top[0]],
        [bottom[1], bottom[2], top[2], top[1]],
      ];
    }

    final floorBounds = !hasLevelDescriptors
        ? [
            DigitRect(
              left: 0,
              top: 0,
              width: schema.canvasSize.width,
              height: schema.canvasSize.depth,
            ),
          ]
        : levels.map((level) => level.planBounds).toList(growable: false);
    final floorElevations = !hasLevelDescriptors
        ? const [0.0]
        : levels.map((level) => level.elevation).toList(growable: false);
    for (var index = 0; index < floorBounds.length; index++) {
      final bounds = floorBounds[index];
      final elevation = floorElevations[index];
      all.addAll([
        projection.project(x: bounds.left, y: bounds.top, elevation: elevation),
        projection.project(x: bounds.right, y: bounds.top, elevation: elevation),
        projection.project(x: bounds.right, y: bounds.bottom, elevation: elevation),
        projection.project(x: bounds.left, y: bounds.bottom, elevation: elevation),
      ]);
    }
    if (all.isEmpty || size.isEmpty) return null;

    final minX = all.map((p) => p.x).reduce((a, b) => a < b ? a : b);
    final maxX = all.map((p) => p.x).reduce((a, b) => a > b ? a : b);
    final minY = all.map((p) => p.y).reduce((a, b) => a < b ? a : b);
    final maxY = all.map((p) => p.y).reduce((a, b) => a > b ? a : b);
    final contentWidth = (maxX - minX).clamp(1.0, double.infinity).toDouble();
    final contentHeight = (maxY - minY).clamp(1.0, double.infinity).toDouble();
    const padding = 28.0;
    final fit = (size.width - padding * 2) / contentWidth;
    final fitY = (size.height - padding * 2) / contentHeight;
    final scale = (fit < fitY ? fit : fitY).clamp(0.01, 100.0).toDouble();
    final offset = Offset(
      (size.width - contentWidth * scale) / 2 - minX * scale,
      (size.height - contentHeight * scale) / 2 - minY * scale,
    );
    Offset mapPoint(DigitProjectedPoint value) =>
        Offset(value.x * scale, value.y * scale) + offset;

    bool contains(List<DigitProjectedPoint> polygon) {
      final points = polygon.map(mapPoint).toList(growable: false);
      var inside = false;
      for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
        final a = points[j];
        final b = points[i];
        final cross = (position.dx - a.dx) * (b.dy - a.dy) -
            (position.dy - a.dy) * (b.dx - a.dx);
        final within = position.dx >= math.min(a.dx, b.dx) - 0.5 &&
            position.dx <= math.max(a.dx, b.dx) + 0.5 &&
            position.dy >= math.min(a.dy, b.dy) - 0.5 &&
            position.dy <= math.max(a.dy, b.dy) + 0.5;
        if (cross.abs() <= 0.5 && within) return true;
        if ((a.dy > position.dy) != (b.dy > position.dy) &&
            position.dx <
                (b.dx - a.dx) * (position.dy - a.dy) / (b.dy - a.dy) + a.dx) {
          inside = !inside;
        }
      }
      return inside;
    }

    for (final element in schema.elements.reversed) {
      final faces = facesById[element.id];
      if (faces != null && faces.any(contains)) return element.id;
    }
    return null;
  }

  @override
  bool shouldRepaint(covariant _IsometricLayoutPainter oldDelegate) =>
      oldDelegate.schema != schema ||
      oldDelegate.selectedIds != selectedIds ||
      oldDelegate.elevationForElement != elevationForElement ||
      oldDelegate.levels != levels ||
      oldDelegate.hasLevelDescriptors != hasLevelDescriptors ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.primaryColor != primaryColor;
}

class _GridPainter extends CustomPainter {
  final double gridSize;
  final Color color;

  const _GridPainter({required this.gridSize, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (gridSize <= 0) return;
    final paint = Paint()
      ..color = color.withOpacity(0.4)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.gridSize != gridSize || oldDelegate.color != color;
}

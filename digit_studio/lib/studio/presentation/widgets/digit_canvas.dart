import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/studio_controller.dart';
import '../../application/studio_state.dart';
import '../../domain/domain_preset.dart';
import '../../domain/geometry.dart';
import '../../domain/layout_element.dart';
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
  const LayoutCanvas({super.key});

  @override
  ConsumerState<LayoutCanvas> createState() => LayoutCanvasState();
}

class LayoutCanvasState extends ConsumerState<LayoutCanvas> {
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
    for (final element in schema.elements) {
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

    final content = Transform(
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
            for (final element in schema.elements)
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
        ),
      ),
    );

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
              if (isDesign && HardwareKeyboard.instance.isShiftPressed) {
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
            onTap: () => controller.clearSelection(),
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

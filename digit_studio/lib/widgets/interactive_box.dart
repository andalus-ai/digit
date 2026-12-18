import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemMouseCursor;

/// Which resize handle is being dragged, in the box's own (unrotated)
/// local frame.
enum _Handle { topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left }

/// A generic move / resize / rotate interactive box.
///
/// This widget is intentionally domain-agnostic — it knows nothing about
/// layout elements, digital twins, or any specific app. Give it a size, a
/// rotation and a child, and it reports move/resize/rotate gestures via
/// callbacks; the caller owns whatever state those gestures should update.
/// That makes it reusable for anything that needs draggable/resizable/
/// rotatable boxes on a canvas (a layout designer, a slide editor, an
/// image-annotation tool, a form builder, ...).
///
/// Two implementation details worth knowing if you're extending this:
///
/// 1. Resize handles live *inside* the same `Transform.rotate` as the box's
///    content. Flutter's hit-testing inverts arbitrary transform matrices
///    (rotation included) when computing a nested `GestureDetector`'s
///    local `delta`, so a handle's reported delta is already expressed in
///    the box's own local width/height axes regardless of on-screen
///    rotation — no manual trigonometry needed for resize.
/// 2. Rotation instead needs the *global* pointer position (rotation is
///    inherently about the angle from the box's center in a fixed frame,
///    not something a local delta can express), so the rotate handle uses
///    `details.globalPosition` and a `GlobalKey` to find the box's current
///    on-screen center.
///
/// Resizing grows/shrinks the box symmetrically around its own center, so
/// the caller never has to separately adjust position when only size
/// changes — "position = center" stays the single source of truth.
class InteractiveBox extends StatefulWidget {
  final double width;
  final double height;
  final double rotationDeg;
  final bool selected;
  final bool interactive;
  final bool locked;
  final double minWidth;
  final double minHeight;
  final Widget child;
  final Color accentColor;

  final VoidCallback? onTap;
  final ValueChanged<Offset>? onSecondaryTapUp;
  final VoidCallback? onMoveStart;
  final ValueChanged<Offset>? onMoveUpdate;
  final VoidCallback? onMoveEnd;
  final VoidCallback? onResizeStart;
  final void Function(double width, double height)? onResizeUpdate;
  final VoidCallback? onResizeEnd;
  final VoidCallback? onRotateStart;
  final ValueChanged<double>? onRotateUpdate;
  final VoidCallback? onRotateEnd;

  const InteractiveBox({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.rotationDeg = 0,
    this.selected = false,
    this.interactive = true,
    this.locked = false,
    this.minWidth = 8,
    this.minHeight = 8,
    this.accentColor = Colors.blue,
    this.onTap,
    this.onSecondaryTapUp,
    this.onMoveStart,
    this.onMoveUpdate,
    this.onMoveEnd,
    this.onResizeStart,
    this.onResizeUpdate,
    this.onResizeEnd,
    this.onRotateStart,
    this.onRotateUpdate,
    this.onRotateEnd,
  });

  @override
  State<InteractiveBox> createState() => _InteractiveBoxState();
}

class _InteractiveBoxState extends State<InteractiveBox> {
  final GlobalKey _boxKey = GlobalKey();

  Offset? _globalCenter() {
    final box = _boxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _handleResizeUpdate(_Handle handle, Offset localDelta) {
    var widthDelta = 0.0;
    var heightDelta = 0.0;
    switch (handle) {
      case _Handle.topLeft:
        widthDelta = -localDelta.dx;
        heightDelta = -localDelta.dy;
        break;
      case _Handle.top:
        heightDelta = -localDelta.dy;
        break;
      case _Handle.topRight:
        widthDelta = localDelta.dx;
        heightDelta = -localDelta.dy;
        break;
      case _Handle.right:
        widthDelta = localDelta.dx;
        break;
      case _Handle.bottomRight:
        widthDelta = localDelta.dx;
        heightDelta = localDelta.dy;
        break;
      case _Handle.bottom:
        heightDelta = localDelta.dy;
        break;
      case _Handle.bottomLeft:
        widthDelta = -localDelta.dx;
        heightDelta = localDelta.dy;
        break;
      case _Handle.left:
        widthDelta = -localDelta.dx;
        break;
    }
    final newWidth = math.max(widget.minWidth, widget.width + widthDelta);
    final newHeight = math.max(widget.minHeight, widget.height + heightDelta);
    widget.onResizeUpdate?.call(newWidth, newHeight);
  }

  void _handleRotateUpdate(Offset globalPosition) {
    final center = _globalCenter();
    if (center == null) return;
    final angleRad = math.atan2(globalPosition.dy - center.dy, globalPosition.dx - center.dx);
    // +90° because the rotate handle sits above the box (angle 0 there
    // corresponds to atan2 = -90°, i.e. "straight up").
    var angleDeg = angleRad * 180 / math.pi + 90;
    angleDeg %= 360;
    if (angleDeg < 0) angleDeg += 360;
    widget.onRotateUpdate?.call(angleDeg);
  }

  @override
  Widget build(BuildContext context) {
    final canInteract = widget.interactive && !widget.locked;
    final showHandles = widget.selected && canInteract;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onSecondaryTapUp: widget.onSecondaryTapUp == null ? null : (details) => widget.onSecondaryTapUp!(details.globalPosition),
      onPanStart: canInteract ? (_) => widget.onMoveStart?.call() : null,
      onPanUpdate: canInteract ? (details) => widget.onMoveUpdate?.call(details.delta) : null,
      onPanEnd: canInteract ? (_) => widget.onMoveEnd?.call() : null,
      child: Transform.rotate(
        angle: widget.rotationDeg * math.pi / 180,
        child: SizedBox(
          key: _boxKey,
          width: widget.width,
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: widget.child),
              if (widget.locked)
                const Positioned(
                  left: 2,
                  top: 2,
                  child: Icon(Icons.lock_outline, size: 12, color: Colors.black45),
                ),
              if (showHandles) ..._buildHandles(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildHandles() {
    const handleSize = 10.0;
    const half = handleSize / 2;
    final w = widget.width;
    final h = widget.height;

    Widget resizeHandle(_Handle handle, Offset anchor, SystemMouseCursor cursor) {
      return Positioned(
        left: anchor.dx - half,
        top: anchor.dy - half,
        child: MouseRegion(
          cursor: cursor,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => widget.onResizeStart?.call(),
            onPanUpdate: (details) => _handleResizeUpdate(handle, details.delta),
            onPanEnd: (_) => widget.onResizeEnd?.call(),
            child: Container(
              width: handleSize,
              height: handleSize,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: widget.accentColor, width: 1.5),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return [
      // Selection outline.
      Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: widget.accentColor, width: 1.5))),
        ),
      ),
      resizeHandle(_Handle.topLeft, const Offset(0, 0), SystemMouseCursors.resizeUpLeftDownRight),
      resizeHandle(_Handle.top, Offset(w / 2, 0), SystemMouseCursors.resizeUpDown),
      resizeHandle(_Handle.topRight, Offset(w, 0), SystemMouseCursors.resizeUpRightDownLeft),
      resizeHandle(_Handle.right, Offset(w, h / 2), SystemMouseCursors.resizeLeftRight),
      resizeHandle(_Handle.bottomRight, Offset(w, h), SystemMouseCursors.resizeUpLeftDownRight),
      resizeHandle(_Handle.bottom, Offset(w / 2, h), SystemMouseCursors.resizeUpDown),
      resizeHandle(_Handle.bottomLeft, Offset(0, h), SystemMouseCursors.resizeUpRightDownLeft),
      resizeHandle(_Handle.left, Offset(0, h / 2), SystemMouseCursors.resizeLeftRight),
      // Rotate handle + connecting line, offset above the top edge.
      Positioned(
        left: w / 2 - 0.5,
        top: -20,
        child: IgnorePointer(child: Container(width: 1, height: 20, color: widget.accentColor.withOpacity(0.6))),
      ),
      Positioned(
        left: w / 2 - half,
        top: -28,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => widget.onRotateStart?.call(),
            onPanUpdate: (details) => _handleRotateUpdate(details.globalPosition),
            onPanEnd: (_) => widget.onRotateEnd?.call(),
            child: Container(
              width: handleSize,
              height: handleSize,
              decoration: BoxDecoration(
                color: widget.accentColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

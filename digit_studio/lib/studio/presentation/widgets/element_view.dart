import 'package:flutter/material.dart';

import '../../../widgets/interactive_box.dart';
import '../../application/studio_state.dart';
import '../../domain/digit_element.dart';
import '../theme/element_visuals.dart';

/// Renders a single [LayoutElement] on the canvas using the generic,
/// reusable `InteractiveBox` for move/resize/rotate — this file only knows
/// how to turn a [LayoutElement] into that widget's parameters and how to
/// paint its content (shape, label, status tint).
class ElementView extends StatelessWidget {
  final LayoutElement element;
  final double pixelsPerMeter;
  final bool selected;
  final bool readOnly;
  final StudioMode mode;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onSecondaryTapUp;
  final VoidCallback? onMoveStart;
  final ValueChanged<Offset>? onMoveUpdate;
  final VoidCallback? onMoveEnd;
  final VoidCallback? onResizeStart;
  final void Function(double widthMeters, double heightMeters)? onResizeUpdate;
  final VoidCallback? onRotateStart;
  final ValueChanged<double>? onRotateUpdate;

  const ElementView({
    super.key,
    required this.element,
    required this.pixelsPerMeter,
    required this.selected,
    required this.readOnly,
    required this.mode,
    required this.onTap,
    this.onSecondaryTapUp,
    this.onMoveStart,
    this.onMoveUpdate,
    this.onMoveEnd,
    this.onResizeStart,
    this.onResizeUpdate,
    this.onRotateStart,
    this.onRotateUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final width = element.size.width * pixelsPerMeter;
    final height = element.size.depth * pixelsPerMeter;
    final left = element.position.x * pixelsPerMeter - width / 2;
    final top = element.position.y * pixelsPerMeter - height / 2;

    final baseColor = ElementVisuals.colorFor(element.typeId);
    final tint = mode == StudioMode.operate ? ElementVisuals.statusColor(element.status) : baseColor;
    final icon = ElementVisuals.iconFor(element.typeId);

    Widget content = Container(
      decoration: BoxDecoration(
        color: tint.withOpacity(mode == StudioMode.operate ? 0.35 : 0.55),
        border: Border.all(color: tint, width: 1.2),
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      child: width > 28 && height > 20
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) Icon(icon, size: 14, color: tint),
                    if (element.label.isNotEmpty)
                      Text(element.label, style: Theme.of(context).textTheme.labelSmall, maxLines: 1),
                  ],
                ),
              ),
            )
          : null,
    );

    if (mode == StudioMode.operate) {
      content = Stack(
        clipBehavior: Clip.none,
        children: [
          content,
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: ElementVisuals.statusColor(element.status),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
              ),
            ),
          ),
        ],
      );
    }

    return Positioned(
      left: left,
      top: top,
      child: InteractiveBox(
        width: width,
        height: height,
        rotationDeg: element.rotationDeg,
        selected: selected,
        interactive: !readOnly,
        locked: element.locked,
        accentColor: Theme.of(context).colorScheme.primary,
        onTap: onTap,
        onSecondaryTapUp: onSecondaryTapUp,
        onMoveStart: onMoveStart,
        onMoveUpdate: onMoveUpdate,
        onMoveEnd: onMoveEnd,
        onResizeStart: onResizeStart,
        onResizeUpdate: onResizeUpdate == null
            ? null
            : (w, h) => onResizeUpdate!(w / pixelsPerMeter, h / pixelsPerMeter),
        onRotateStart: onRotateStart,
        onRotateUpdate: onRotateUpdate,
        child: content,
      ),
    );
  }
}

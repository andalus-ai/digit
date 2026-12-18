import 'package:alhambra_layout_core/layout_core.dart';

/// Grid snapping policy. A null grid size disables snapping.
final class LayoutSnapSettings {
  LayoutSnapSettings({this.gridSize, this.snapToGrid = true}) {
    if (gridSize != null && (!gridSize!.isFinite || gridSize! <= 0)) {
      throw ArgumentError.value(gridSize, 'gridSize');
    }
  }

  final double? gridSize;
  final bool snapToGrid;

  LayoutPoint snapPoint(LayoutPoint point) {
    point.validated();
    if (!snapToGrid || gridSize == null) return point;
    return LayoutPoint(_snap(point.x, gridSize!), _snap(point.y, gridSize!));
  }

  LayoutRect snapRect(LayoutRect rect) {
    rect.validated();
    final origin = snapPoint(rect.position);
    return LayoutRect(
      left: origin.x,
      top: origin.y,
      width: rect.width,
      height: rect.height,
    );
  }
}

double _snap(double value, double step) => (value / step).round() * step;

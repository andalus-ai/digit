import 'package:alhambra_layout_core/layout_core.dart';

/// Maps world-space layout coordinates to editor viewport coordinates.
final class LayoutViewport {
  LayoutViewport({
    this.translation = const LayoutPoint(0, 0),
    this.scale = 1,
    this.minScale = 0.1,
    this.maxScale = 8,
  }) {
    translation.validated();
    if (!scale.isFinite || !minScale.isFinite || !maxScale.isFinite ||
        minScale <= 0 || maxScale < minScale ||
        scale < minScale || scale > maxScale) {
      throw ArgumentError('Viewport scale bounds and scale must be finite, positive and ordered.');
    }
  }

  /// Screen-space location of world origin.
  final LayoutPoint translation;
  final double scale;
  final double minScale;
  final double maxScale;

  LayoutPoint worldToScreen(LayoutPoint world) {
    world.validated();
    return LayoutPoint(
      translation.x + world.x * scale,
      translation.y + world.y * scale,
    );
  }

  LayoutPoint screenToWorld(LayoutPoint screen) {
    screen.validated();
    return LayoutPoint(
      (screen.x - translation.x) / scale,
      (screen.y - translation.y) / scale,
    );
  }

  LayoutViewport panBy(LayoutPoint screenDelta) {
    screenDelta.validated();
    return LayoutViewport(
      translation: translation.translate(screenDelta.x, screenDelta.y),
      scale: scale,
      minScale: minScale,
      maxScale: maxScale,
    );
  }

  /// Zooms around a screen point without moving the world point beneath it.
  LayoutViewport zoomAt(double requestedScale, LayoutPoint screenAnchor) {
    screenAnchor.validated();
    if (!requestedScale.isFinite) {
      throw ArgumentError.value(requestedScale, 'requestedScale');
    }
    final nextScale = requestedScale.clamp(minScale, maxScale).toDouble();
    final worldAnchor = screenToWorld(screenAnchor);
    return LayoutViewport(
      translation: LayoutPoint(
        screenAnchor.x - worldAnchor.x * nextScale,
        screenAnchor.y - worldAnchor.y * nextScale,
      ),
      scale: nextScale,
      minScale: minScale,
      maxScale: maxScale,
    );
  }
}

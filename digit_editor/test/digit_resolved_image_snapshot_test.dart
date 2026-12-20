import 'dart:ui' as ui;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ui.Image image;

  setUp(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 8, 8),
      ui.Paint()..color = const ui.Color(0xFFFF0000),
    );
    final picture = recorder.endRecording();
    image = await picture.toImage(8, 8);
    picture.dispose();
  });

  tearDown(() => image.dispose());

  test('snapshot resolves only the exact immutable asset version', () {
    final snapshot = LayoutResolvedImageSnapshot({
      const LayoutAssetVersionRef(assetId: 'floor-plan', version: 3): image,
    });
    expect(snapshot.imageFor(
      const LayoutAssetVersionRef(assetId: 'floor-plan', version: 3),
    ), same(image));
    expect(snapshot.imageFor(
      const LayoutAssetVersionRef(assetId: 'floor-plan', version: 4),
    ), isNull);
  });

  test('image renderer registers its namespaced kind', () {
    final snapshot = LayoutResolvedImageSnapshot({
      const LayoutAssetVersionRef(assetId: 'floor-plan', version: 1): image,
    });
    final renderer = LayoutImageNodeRenderer.create(snapshot: snapshot);
    expect(renderer.kind, 'layout.image');
    expect(LayoutComponentRegistry([renderer]).rendererFor('layout.image'),
        same(renderer));
  });

  test('image renderer paints a resolved placement synchronously', () {
    const reference =
        LayoutAssetVersionRef(assetId: 'floor-plan', version: 1);
    final snapshot = LayoutResolvedImageSnapshot({reference: image});
    final renderer = LayoutImageNodeRenderer.create(snapshot: snapshot);
    final node = LayoutNode(
      id: 'image-1',
      kind: LayoutImageNodeRenderer.kind,
      geometry: const LayoutRect(left: 0, top: 0, width: 40, height: 30),
      properties: {
        LayoutImageNodeRenderer.propertyKey: LayoutImagePlacement(
          asset: reference,
          fit: LayoutImageFit.cover,
          crop: const LayoutNormalizedCrop(
            left: 0.1, top: 0.1, width: 0.8, height: 0.8,
          ),
          opacity: 0.7,
          rotationDegrees: 15,
          flipHorizontal: true,
        ).toJson(),
      },
    );
    final recorder = ui.PictureRecorder();
    renderer.paint(
      ui.Canvas(recorder),
      const ui.Rect.fromLTWH(0, 0, 40, 30),
      node,
      false,
      1,
    );
    recorder.endRecording().dispose();
  });

  test('background painter covers solid, gradient, pattern and image modes', () {
    const reference = LayoutAssetVersionRef(assetId: 'background', version: 2);
    final snapshot = LayoutResolvedImageSnapshot({reference: image});
    final backgrounds = [
      LayoutCanvasBackground(kind: LayoutBackgroundKind.solid,
          colorArgb: 0xFFFFFFFF),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.linearGradient,
          gradientStops: const [
            LayoutGradientStop(position: 0, colorArgb: 0xFFFFFFFF),
            LayoutGradientStop(position: 1, colorArgb: 0xFF000000),
          ]),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.pattern,
          pattern: LayoutBackgroundPattern.grid),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.pattern,
          pattern: LayoutBackgroundPattern.dots),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.pattern,
          pattern: LayoutBackgroundPattern.diagonal),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.image,
          imageAsset: reference),
    ];
    for (final background in backgrounds) {
      final recorder = ui.PictureRecorder();
      LayoutCanvasBackgroundPainter.paint(
        ui.Canvas(recorder),
        const ui.Rect.fromLTWH(0, 0, 100, 80),
        background,
        snapshot,
      );
      recorder.endRecording().dispose();
    }
  });
}

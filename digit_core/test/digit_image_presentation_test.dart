import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  test('image placement round trips crop, immutable asset version and transforms', () {
    final value = LayoutImagePlacement(
      asset: const LayoutAssetVersionRef(assetId: 'asset-1', version: 3),
      fit: LayoutImageFit.cover,
      crop: const LayoutNormalizedCrop(left: .1, top: .2, width: .7, height: .6),
      opacity: .65,
      rotationDegrees: 27,
      flipHorizontal: true,
      includeInExport: false,
    );
    final decoded = LayoutImagePresentationCodec.decodePlacement(
      LayoutImagePresentationCodec.encodePlacement(value),
    );
    expect(decoded.asset.version, 3);
    expect(decoded.fit, LayoutImageFit.cover);
    expect(decoded.crop.left, .1);
    expect(decoded.opacity, .65);
    expect(decoded.rotationDegrees, 27);
    expect(decoded.flipHorizontal, isTrue);
    expect(decoded.includeInExport, isFalse);
  });

  test('rejects invalid crop, opacity and asset version', () {
    expect(() => const LayoutNormalizedCrop(left: .8, width: .3).validated(), throwsArgumentError);
    expect(() => LayoutImagePlacement(
      asset: const LayoutAssetVersionRef(assetId: 'a', version: 1), opacity: 1.1,
    ).validated(), throwsArgumentError);
    expect(() => const LayoutAssetVersionRef(assetId: 'a', version: 0).validated(), throwsArgumentError);
  });

  test('round trips solid, gradient, pattern and image backgrounds', () {
    final values = [
      LayoutCanvasBackground(kind: LayoutBackgroundKind.solid, colorArgb: 0xfff5f2ec),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.linearGradient, gradientStops: const [
        LayoutGradientStop(position: 0, colorArgb: 0xff000000),
        LayoutGradientStop(position: 1, colorArgb: 0xffffffff),
      ], gradientAngleDegrees: 45),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.pattern,
        pattern: LayoutBackgroundPattern.dots, patternSpacing: 18, includeInExport: false),
      LayoutCanvasBackground(kind: LayoutBackgroundKind.image,
        imageAsset: const LayoutAssetVersionRef(assetId: 'floor-plan', version: 2),
        imageOpacity: .4,
        imageCrop: const LayoutNormalizedCrop(left: .1, top: .1, width: .8, height: .8)),
    ];
    for (final value in values) {
      final decoded = LayoutImagePresentationCodec.decodeBackground(
        LayoutImagePresentationCodec.encodeBackground(value),
      );
      expect(decoded.kind, value.kind);
      expect(decoded.includeInExport, value.includeInExport);
    }
    final image = LayoutImagePresentationCodec.decodeBackground(
      LayoutImagePresentationCodec.encodeBackground(values.last),
    );
    expect(image.imageAsset!.assetId, 'floor-plan');
    expect(image.imageAsset!.version, 2);
    expect(image.imageOpacity, .4);
  });

  test('rejects incomplete variants and invalid gradient/pattern values', () {
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.image).validated(), throwsArgumentError);
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.linearGradient,
      gradientStops: const [LayoutGradientStop(position: 0, colorArgb: 0)]).validated(), throwsArgumentError);
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.pattern, patternSpacing: 0).validated(), throwsArgumentError);
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.solid, colorArgb: -1).validated(), throwsArgumentError);
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.linearGradient,
      gradientStops: const [
        LayoutGradientStop(position: .8, colorArgb: 0),
        LayoutGradientStop(position: .2, colorArgb: 1),
      ]).validated(), throwsArgumentError);
    expect(() => LayoutCanvasBackground(kind: LayoutBackgroundKind.linearGradient,
      gradientStops: const [
        LayoutGradientStop(position: 0, colorArgb: 0),
        LayoutGradientStop(position: 1, colorArgb: 1),
      ]).validated(), returnsNormally);
  });
}

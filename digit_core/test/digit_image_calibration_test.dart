import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('LayoutImageCalibration', () {
    test('converts a horizontal reference to millimetres per pixel', () {
      const calibration = LayoutImageCalibration(
        startX: 0,
        startY: 0.5,
        endX: 1,
        endY: 0.5,
        knownDistanceMm: 500,
        sourcePixelWidth: 2000,
        sourcePixelHeight: 1000,
      );

      expect(calibration.millimetresPerPixel, closeTo(0.25, 1e-9));
      expect(calibration.millimetresForPixels(800), closeTo(200, 1e-9));
      expect(calibration.pixelsForMillimetres(125), closeTo(500, 1e-9));
    });

    test('derives calibrated full-source physical dimensions', () {
      const calibration = LayoutImageCalibration(
        startX: 0,
        startY: 0.5,
        endX: 1,
        endY: 0.5,
        knownDistanceMm: 500,
        sourcePixelWidth: 2000,
        sourcePixelHeight: 1000,
      );

      final size = calibration.physicalDimensions;
      expect(size.widthMm, closeTo(500, 1e-9));
      expect(size.heightMm, closeTo(250, 1e-9));
      expect(size.aspectRatio, closeTo(2, 1e-9));
    });

    test('uses both source axes for diagonal reference', () {
      const calibration = LayoutImageCalibration(
        startX: 0,
        startY: 0,
        endX: 1,
        endY: 1,
        knownDistanceMm: 1000,
        sourcePixelWidth: 3000,
        sourcePixelHeight: 4000,
      );

      expect(calibration.sourcePixelDistance, closeTo(5000, 1e-9));
      expect(calibration.millimetresPerPixel, closeTo(0.2, 1e-9));
    });

    test('round trips optional placement calibration and legacy placement', () {
      const calibration = LayoutImageCalibration(
        startX: 0.1,
        startY: 0.2,
        endX: 0.9,
        endY: 0.2,
        knownDistanceMm: 750,
        sourcePixelWidth: 1600,
        sourcePixelHeight: 900,
      );
      final calibrated = LayoutImagePlacement(
        asset: const LayoutAssetVersionRef(assetId: 'floor-plan', version: 3),
        calibration: calibration,
      );
      final decoded = LayoutImagePlacement.fromJson(calibrated.toJson());
      expect(decoded.calibration!.knownDistanceMm, 750);
      expect(decoded.asset.version, 3);

      final legacy = LayoutImagePlacement(
        asset: const LayoutAssetVersionRef(assetId: 'floor-plan', version: 3),
      ).toJson()
        ..remove('calibration');
      expect(LayoutImagePlacement.fromJson(legacy).calibration, isNull);
    });

    test('rejects invalid or coincident calibration points', () {
      expect(
        () => const LayoutImageCalibration(
          startX: 0.5,
          startY: 0.5,
          endX: 0.5,
          endY: 0.5,
          knownDistanceMm: 100,
          sourcePixelWidth: 1000,
          sourcePixelHeight: 1000,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const LayoutImageCalibration(
          startX: -0.1,
          startY: 0,
          endX: 1,
          endY: 1,
          knownDistanceMm: 100,
          sourcePixelWidth: 1000,
          sourcePixelHeight: 1000,
        ).validated(),
        throwsArgumentError,
      );
    });
  });
}

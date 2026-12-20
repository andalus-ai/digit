import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('DigitCoordinateFrame', () {
    test('defaults to Digit right-handed east/north/up coordinates', () {
      const frame = DigitCoordinateFrame(id: 'site-main');
      expect(frame.validated().xAxis, 'east');
      expect(frame.yAxis, 'north');
      expect(frame.zAxis, 'up');
      expect(frame.unit, DigitCoordinateUnit.logicalUnit);
    });

    test('rejects blank IDs and unsupported axis conventions', () {
      expect(
        () => const DigitCoordinateFrame(id: ' ').validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitCoordinateFrame(
          id: 'legacy',
          yAxis: 'south',
        ).validated(),
        throwsArgumentError,
      );
    });
  });

  group('DigitIsometricProjection', () {
    test('projects plan origin to the projected origin', () {
      final point = DigitIsometricProjection().project(x: 0, y: 0);
      expect(point, const DigitProjectedPoint(0, 0));
    });

    test('projects east and south plan axes symmetrically', () {
      final projection = DigitIsometricProjection();
      final east = projection.project(x: 10, y: 0);
      final south = projection.project(x: 0, y: 10);

      expect(east.x, closeTo(-south.x, 1e-9));
      expect(east.y, closeTo(south.y, 1e-9));
    });

    test('positive elevation projects upward', () {
      final projection = DigitIsometricProjection();
      final ground = projection.project(x: 4, y: 8);
      final elevated = projection.project(x: 4, y: 8, elevation: 3);

      expect(elevated.x, ground.x);
      expect(elevated.y, closeTo(ground.y - 3, 1e-9));
    });

    test('applies scale and rejects invalid inputs', () {
      final point = DigitIsometricProjection(scale: 2).project(x: 1, y: 0);
      expect(point.x, closeTo(2 * 0.8660254037844386, 1e-6));
      expect(
        () => DigitIsometricProjection(scale: 0),
        throwsArgumentError,
      );
      expect(
        () => DigitIsometricProjection().project(x: double.nan, y: 0),
        throwsArgumentError,
      );
    });
  });
}

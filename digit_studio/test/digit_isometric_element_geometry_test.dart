import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutElement _element({
  String id = 'machine-01',
  Point2D position = const Point2D(2, 3),
  Size2D size = const Size2D(4, 2),
  double rotationDeg = 0,
}) => LayoutElement(
  id: id,
  typeId: 'factory.machine',
  label: id,
  position: position,
  size: size,
  rotationDeg: rotationDeg,
);

void main() {
  group('DigitIsometricElementGeometry', () {
    const projection = DigitIsometricProjection();

    test('projects rotated footprint into matching bottom and top faces', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(rotationDeg: 90),
        projection: projection,
        elevation: 2,
        previewHeight: 1,
      );

      expect(geometry.elementId, 'machine-01');
      expect(geometry.bottom, hasLength(4));
      expect(geometry.top, hasLength(4));
      for (var i = 0; i < 4; i++) {
        expect(geometry.top[i].y, closeTo(geometry.bottom[i].y - 1, 1e-9));
        expect(geometry.top[i].x, closeTo(geometry.bottom[i].x, 1e-9));
      }
    });

    test('contains points inside the projected top face, not outside it', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(),
        projection: projection,
      );
      final center = projection.project(x: 4, y: 4, elevation: 0.6);

      expect(geometry.containsTopFace(center), isTrue);
      expect(
        geometry.containsTopFace(const DigitProjectedPoint(1000, 1000)),
        isFalse,
      );
    });

    test('includes edge points and rejects invalid tolerance', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(),
        projection: projection,
      );
      final edge = geometry.top.first;

      expect(geometry.containsTopFace(edge), isTrue);
      expect(
        geometry.containsTopFace(edge, tolerance: -1),
        isFalse,
      );
    });

    test('topmost painter-order geometry wins overlapping hit tests', () {
      final first = DigitIsometricElementGeometry.fromElement(
        _element(id: 'first'),
        projection: projection,
      );
      final second = DigitIsometricElementGeometry.fromElement(
        _element(id: 'second'),
        projection: projection,
      );
      final point = projection.project(x: 4, y: 4, elevation: 0.6);

      expect(
        hitTestIsometricElements([first, second], point),
        'second',
      );
    });

    test('rejects negative preview height', () {
      expect(
        () => DigitIsometricElementGeometry.fromElement(
          _element(),
          projection: projection,
          previewHeight: -1,
        ),
        throwsArgumentError,
      );
    });
  });
}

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
    final projection = DigitIsometricProjection();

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

    test('viewport transform round-trips projected coordinates', () {
      final points = [
        const DigitProjectedPoint(-2, 1),
        const DigitProjectedPoint(8, 1),
        const DigitProjectedPoint(8, 6),
        const DigitProjectedPoint(-2, 6),
      ];
      final transform = DigitIsometricViewportTransform.fit(
        points: points,
        width: 640,
        height: 480,
      );

      for (final projected in points) {
        final viewport = transform.projectedToViewport(projected);
        final restored = transform.viewportToProjected(
          viewport.x,
          viewport.y,
        );
        expect(restored.x, closeTo(projected.x, 1e-9));
        expect(restored.y, closeTo(projected.y, 1e-9));
        expect(viewport.x, inInclusiveRange(0, 640));
        expect(viewport.y, inInclusiveRange(0, 480));
      }
    });

    test('viewport transform uses centered fit and rejects invalid input', () {
      final transform = DigitIsometricViewportTransform.fit(
        points: const [
          DigitProjectedPoint(0, 0),
          DigitProjectedPoint(10, 10),
        ],
        width: 400,
        height: 200,
      );
      final center = transform.projectedToViewport(
        const DigitProjectedPoint(5, 5),
      );

      expect(center.x, closeTo(200, 1e-9));
      expect(center.y, closeTo(100, 1e-9));
      expect(
        () => DigitIsometricViewportTransform.fit(
          points: const [],
          width: 400,
          height: 200,
        ),
        throwsArgumentError,
      );
    });

    test('marquee selects a top face when its center is enclosed', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(),
        projection: projection,
      );
      final transform = DigitIsometricViewportTransform.fit(
        points: geometry.top,
        width: 500,
        height: 400,
      );
      final center = transform.projectedToViewport(
        projection.project(x: 4, y: 4, elevation: 0.6),
      );
      final selected = selectIsometricElementsInViewportRect(
        [geometry],
        transform: transform,
        marquee: DigitIsometricViewportRect(
          left: center.x - 4,
          top: center.y - 4,
          right: center.x + 4,
          bottom: center.y + 4,
        ),
      );

      expect(selected, {'machine-01'});
    });

    test('marquee selects partial polygon overlap but not a distant rectangle', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(),
        projection: projection,
      );
      final transform = DigitIsometricViewportTransform.fit(
        points: geometry.top,
        width: 500,
        height: 400,
      );
      final first = transform.projectedToViewport(geometry.top.first);
      final second = transform.projectedToViewport(geometry.top[1]);
      final partial = selectIsometricElementsInViewportRect(
        [geometry],
        transform: transform,
        marquee: DigitIsometricViewportRect(
          left: (first.x + second.x) / 2 - 1,
          top: (first.y + second.y) / 2 - 1,
          right: (first.x + second.x) / 2 + 1,
          bottom: (first.y + second.y) / 2 + 1,
        ),
      );
      final distant = selectIsometricElementsInViewportRect(
        [geometry],
        transform: transform,
        marquee: DigitIsometricViewportRect(
          left: 0,
          top: 0,
          right: 8,
          bottom: 8,
        ),
      );

      expect(partial, {'machine-01'});
      expect(distant, isEmpty);
    });

    test('marquee handles edge contact and normalizes drag direction', () {
      final geometry = DigitIsometricElementGeometry.fromElement(
        _element(),
        projection: projection,
      );
      final transform = DigitIsometricViewportTransform.fit(
        points: geometry.top,
        width: 500,
        height: 400,
      );
      final point = transform.projectedToViewport(geometry.top.first);
      final selected = selectIsometricElementsInViewportRect(
        [geometry],
        transform: transform,
        marquee: DigitIsometricViewportRect(
          left: point.x + 2,
          top: point.y + 2,
          right: point.x - 2,
          bottom: point.y - 2,
        ),
      );

      expect(selected, {'machine-01'});
    });

    test('plain marquee replaces the current selection', () {
      expect(
        applyIsometricMarqueeSelection(
          currentSelection: {'a', 'b'},
          hitIds: {'c'},
        ),
        {'c'},
      );
    });

    test('additive marquee preserves current IDs and adds hits', () {
      expect(
        applyIsometricMarqueeSelection(
          currentSelection: {'a', 'b'},
          hitIds: {'b', 'c'},
          additive: true,
        ),
        {'a', 'b', 'c'},
      );
    });

    test('toggle marquee computes symmetric difference', () {
      expect(
        applyIsometricMarqueeSelection(
          currentSelection: {'a', 'b'},
          hitIds: {'b', 'c'},
          toggle: true,
        ),
        {'a', 'c'},
      );
    });

    test('toggle takes precedence when both modifiers are active', () {
      final current = {'a', 'b'};
      final hits = {'b', 'c'};
      final result = applyIsometricMarqueeSelection(
        currentSelection: current,
        hitIds: hits,
        additive: true,
        toggle: true,
      );

      expect(result, {'a', 'c'});
      expect(current, {'a', 'b'});
      expect(hits, {'b', 'c'});
    });

    test('empty plain marquee clears selection', () {
      expect(
        applyIsometricMarqueeSelection(
          currentSelection: {'a'},
          hitIds: const {},
        ),
        isEmpty,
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

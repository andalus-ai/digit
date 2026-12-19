import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const nearBox = DigitSceneBox(
    id: 'near',
    label: 'Near object',
    centerX: 0,
    centerY: 0,
    elevation: 0,
    width: 2,
    depth: 2,
    height: 2,
  );
  const farBox = DigitSceneBox(
    id: 'far',
    label: 'Far object',
    centerX: 0,
    centerY: 0,
    elevation: 4,
    width: 2,
    depth: 2,
    height: 2,
  );

  group('DigitScenePicker', () {
    test('selects the nearest box independent of input order', () {
      final hit = DigitScenePicker.pick(
        ray: const DigitRay3(
          originX: 0,
          originY: 0,
          originZ: 10,
          directionX: 0,
          directionY: 0,
          directionZ: -1,
        ),
        boxes: [nearBox, farBox],
      );

      expect(hit?.nodeId, 'far');
      expect(hit?.distance, 4);
      expect(hit?.pointZ, 6);
      expect(hit?.normalZ, 1);
    });

    test('normalizes ray direction before measuring distance', () {
      final hit = DigitScenePicker.pick(
        ray: const DigitRay3(
          originX: 0,
          originY: 0,
          originZ: 5,
          directionX: 0,
          directionY: 0,
          directionZ: -4,
        ),
        boxes: [nearBox],
      );

      expect(hit?.distance, 3);
      expect(hit?.pointZ, 2);
    });

    test('returns null for a miss and respects maximum distance', () {
      const ray = DigitRay3(
        originX: 5,
        originY: 5,
        originZ: 5,
        directionX: 0,
        directionY: 0,
        directionZ: -1,
      );

      expect(DigitScenePicker.pick(ray: ray, boxes: [nearBox]), isNull);
      expect(
        DigitScenePicker.pick(
          ray: const DigitRay3(
            originX: 0,
            originY: 0,
            originZ: 5,
            directionX: 0,
            directionY: 0,
            directionZ: -1,
          ),
          boxes: [nearBox],
          maxDistance: 3,
        ),
        isNull,
      );
    });

    test('handles rays parallel to box faces and rays starting inside', () {
      final parallelHit = DigitScenePicker.pick(
        ray: const DigitRay3(
          originX: 0,
          originY: -4,
          originZ: 1,
          directionX: 0,
          directionY: 1,
          directionZ: 0,
        ),
        boxes: [nearBox],
      );
      final insideHit = DigitScenePicker.pick(
        ray: const DigitRay3(
          originX: 0,
          originY: 0,
          originZ: 1,
          directionX: 1,
          directionY: 0,
          directionZ: 0,
        ),
        boxes: [nearBox],
      );

      expect(parallelHit?.nodeId, 'near');
      expect(parallelHit?.distance, 3);
      expect(insideHit?.distance, 0);
      expect(insideHit?.pointX, 0);
    });

    test('uses stable ID as a deterministic tie-breaker', () {
      const first = DigitSceneBox(
        id: 'z-node',
        label: 'Z node',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        width: 2,
        depth: 2,
        height: 2,
      );
      const second = DigitSceneBox(
        id: 'a-node',
        label: 'A node',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        width: 2,
        depth: 2,
        height: 2,
      );

      final hit = DigitScenePicker.pick(
        ray: const DigitRay3(
          originX: 0,
          originY: 0,
          originZ: 5,
          directionX: 0,
          directionY: 0,
          directionZ: -1,
        ),
        boxes: [first, second],
      );

      expect(hit?.nodeId, 'a-node');
    });

    test('rejects invalid rays and limits', () {
      expect(
        () => DigitScenePicker.pick(
          ray: const DigitRay3(
            originX: 0,
            originY: 0,
            originZ: 0,
            directionX: 0,
            directionY: 0,
            directionZ: 0,
          ),
          boxes: [nearBox],
        ),
        throwsArgumentError,
      );
      expect(
        () => DigitScenePicker.pick(
          ray: const DigitRay3(
            originX: 0,
            originY: 0,
            originZ: 0,
            directionX: 1,
            directionY: 0,
            directionZ: 0,
          ),
          boxes: [nearBox],
          maxDistance: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}

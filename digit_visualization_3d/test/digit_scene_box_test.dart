import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitSceneBox', () {
    test('accepts a finite positive-volume scene node', () {
      const box = DigitSceneBox(
        id: 'table-01',
        label: 'Dining table',
        centerX: 4,
        centerY: 3,
        elevation: 0,
        width: 1.8,
        depth: 0.9,
        height: 0.75,
      );

      expect(box.validated(), same(box));
    });

    test('rejects blank identities and labels', () {
      const box = DigitSceneBox(
        id: ' ',
        label: 'Dining table',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        width: 1,
        depth: 1,
        height: 1,
      );

      expect(box.validated, throwsArgumentError);
    });

    test('accepts a finite plan rotation', () {
      const box = DigitSceneBox(
        id: 'rotated-01',
        label: 'Rotated object',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        width: 2,
        depth: 1,
        height: 1,
        rotationDeg: 37,
      );

      expect(box.validated().rotationDeg, 37);
    });

    test(
      'rejects non-finite coordinates, rotation and non-positive dimensions',
      () {
        const nonFinite = DigitSceneBox(
          id: 'node-1',
          label: 'Node',
          centerX: double.nan,
          centerY: 0,
          elevation: 0,
          width: 1,
          depth: 1,
          height: 1,
        );
        const nonFiniteRotation = DigitSceneBox(
          id: 'node-3',
          label: 'Node',
          centerX: 0,
          centerY: 0,
          elevation: 0,
          width: 1,
          depth: 1,
          height: 1,
          rotationDeg: double.infinity,
        );
        const zeroHeight = DigitSceneBox(
          id: 'node-2',
          label: 'Node',
          centerX: 0,
          centerY: 0,
          elevation: 0,
          width: 1,
          depth: 1,
          height: 0,
        );

        expect(nonFinite.validated, throwsArgumentError);
        expect(nonFiniteRotation.validated, throwsArgumentError);
          expect(zeroHeight.validated, throwsArgumentError);

      },
    );
  });
}

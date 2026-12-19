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

    test('rejects non-finite coordinates and non-positive dimensions', () {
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
      expect(zeroHeight.validated, throwsArgumentError);
    });
  });
}

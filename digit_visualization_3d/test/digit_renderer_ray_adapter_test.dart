import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  group('DigitRendererRayAdapter', () {
    test('maps renderer Y-up ray into Digit Z-up coordinates', () {
      final rendererRay = vm.Ray.originDirection(
        vm.Vector3(1, 2, 3),
        vm.Vector3(4, 5, 6),
      );

      final digitRay = DigitRendererRayAdapter.toDigitRay(rendererRay);

      expect(digitRay.originX, 1);
      expect(digitRay.originY, -3);
      expect(digitRay.originZ, 2);
      expect(digitRay.directionX, 4);
      expect(digitRay.directionY, -6);
      expect(digitRay.directionZ, 5);
    });
  });
}

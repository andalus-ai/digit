import 'package:vector_math/vector_math.dart' as vm;

import 'digit_scene_picker.dart';

/// Converts Flutter Scene's Y-up renderer ray into Digit's Z-up world frame.
///
/// Renderer coordinates map as (x, y, z) -> Digit (x, -z, y). Keeping this
/// conversion at the visualization boundary prevents renderer conventions
/// from leaking into Digit Core or persisted spatial documents.
abstract final class DigitRendererRayAdapter {
  static DigitRay3 toDigitRay(vm.Ray rendererRay) {
    final origin = rendererRay.origin;
    final direction = rendererRay.direction;
    return DigitRay3(
      originX: origin.x,
      originY: -origin.z,
      originZ: origin.y,
      directionX: direction.x,
      directionY: -direction.z,
      directionZ: direction.y,
    );
  }
}

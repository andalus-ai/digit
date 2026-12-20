import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('DigitVector3', () {
    test('provides immutable zero and one values', () {
      expect(DigitVector3.zero, const DigitVector3(0, 0, 0));
      expect(DigitVector3.one, const DigitVector3(1, 1, 1));
      expect(const DigitVector3(1, 2, 3).validated(),
          const DigitVector3(1, 2, 3));
    });

    test('rejects non-finite components', () {
      expect(
        () => const DigitVector3(double.nan, 0, 0).validated(),
        throwsArgumentError,
      );
    });
  });

  group('DigitQuaternion', () {
    test('normalizes values and canonicalizes equivalent signs', () {
      expect(
        const DigitQuaternion(0, 0, 0, 2).normalized(),
        DigitQuaternion.identity,
      );
      expect(
        const DigitQuaternion(0, 0, 0, -1).normalized(),
        DigitQuaternion.identity,
      );
      expect(
        const DigitQuaternion(0, 0, 0, 1).validated(),
        DigitQuaternion.identity,
      );
    });

    test('rejects zero, non-finite and non-unit quaternions at validation', () {
      expect(
        () => const DigitQuaternion(0, 0, 0, 0).normalized(),
        throwsArgumentError,
      );
      expect(
        () => const DigitQuaternion(double.infinity, 0, 0, 1).normalized(),
        throwsArgumentError,
      );
      expect(
        () => const DigitQuaternion(0, 0, 0, 2).validated(),
        throwsArgumentError,
      );
    });

    test('rejects invalid validation tolerances', () {
      const quaternion = DigitQuaternion.identity;
      expect(
        () => quaternion.validated(tolerance: -1),
        throwsArgumentError,
      );
      expect(
        () => quaternion.validated(tolerance: double.nan),
        throwsArgumentError,
      );
      expect(
        () => quaternion.validated(tolerance: double.infinity),
        throwsArgumentError,
      );
    });

    test('uses deterministic sign for half-turn rotations', () {
      final positive = const DigitQuaternion(-1, 0, 0, 0).normalized();
      expect(positive, const DigitQuaternion(1, 0, 0, 0));
      expect(positive.validated(), positive);
    });
  });

  group('DigitSpatialTransform', () {
    test('defaults to identity TRS', () {
      const transform = DigitSpatialTransform();
      expect(transform.translation, DigitVector3.zero);
      expect(transform.rotation, DigitQuaternion.identity);
      expect(transform.scale, DigitVector3.one);
      expect(transform.validated(), transform);
    });

    test('supports non-uniform positive scale', () {
      const transform = DigitSpatialTransform(
        translation: DigitVector3(2, 3, 4),
        rotation: DigitQuaternion(0, 0, 0, 1),
        scale: DigitVector3(2, 1.5, 0.5),
      );
      expect(transform.validated(), transform);
    });

    test('rejects zero/negative scale and non-normalized rotation', () {
      expect(
        () => const DigitSpatialTransform(
          scale: DigitVector3(1, 0, 1),
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialTransform(
          scale: DigitVector3(1, -1, 1),
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialTransform(
          rotation: DigitQuaternion(0, 0, 0, 2),
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialTransform(
          rotation: DigitQuaternion(0, 0, 0, -1),
        ).validated(),
        throwsArgumentError,
      );
    });

    test('rejects non-finite translation or scale', () {
      expect(
        () => const DigitSpatialTransform(
          translation: DigitVector3(double.nan, 0, 0),
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialTransform(
          scale: DigitVector3(1, double.infinity, 1),
        ).validated(),
        throwsArgumentError,
      );
    });
  });

  group('DigitSpatialGeometry', () {
    test('represents unknown height without inventing a physical extent', () {
      const geometry = DigitSpatialGeometry(
        footprintWidth: 2.4,
        footprintDepth: 1.2,
      );
      expect(geometry.height, isNull);
      expect(geometry.validated(), geometry);
    });

    test('accepts explicitly authored height and transform', () {
      const geometry = DigitSpatialGeometry(
        footprintWidth: 2,
        footprintDepth: 3,
        height: 1.5,
        transform: DigitSpatialTransform(
          translation: DigitVector3(10, 20, 0.5),
          scale: DigitVector3(1, 2, 1),
        ),
      );
      expect(geometry.validated(), geometry);
    });

    test('rejects invalid footprint and authored height', () {
      expect(
        () => const DigitSpatialGeometry(
          footprintWidth: 0,
          footprintDepth: 1,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialGeometry(
          footprintWidth: 1,
          footprintDepth: double.infinity,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialGeometry(
          footprintWidth: 1,
          footprintDepth: 1,
          height: 0,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitSpatialGeometry(
          footprintWidth: 1,
          footprintDepth: 1,
          height: double.nan,
        ).validated(),
        throwsArgumentError,
      );
    });
  });
}

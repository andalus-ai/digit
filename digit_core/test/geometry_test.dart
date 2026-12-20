import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('LayoutPoint', () {
    test('translates without framework geometry types', () {
      expect(const LayoutPoint(10, 20).translate(2, -5),
          const LayoutPoint(12, 15));
    });

    test('rejects non-finite coordinates when validated', () {
      expect(
        () => const LayoutPoint(double.nan, 0).validated(),
        throwsArgumentError,
      );
    });
  });

  group('LayoutSize', () {
    test('accepts finite non-negative dimensions', () {
      expect(const LayoutSize(120, 80).validated(),
          const LayoutSize(120, 80));
    });

    test('rejects negative and non-finite dimensions', () {
      expect(() => const LayoutSize(-1, 10).validated(), throwsArgumentError);
      expect(
        () => const LayoutSize(double.infinity, 10).validated(),
        throwsArgumentError,
      );
    });
  });

  group('LayoutRect', () {
    test('converts to position and size', () {
      const rect = LayoutRect(
        left: 12,
        top: 24,
        width: 300,
        height: 180,
      );

      expect(rect.position, const LayoutPoint(12, 24));
      expect(rect.size, const LayoutSize(300, 180));
      expect(rect.right, 312);
      expect(rect.bottom, 204);
    });

    test('constructs from position and size', () {
      expect(
        LayoutRect.fromPositionAndSize(
          const LayoutPoint(4, 8),
          const LayoutSize(40, 20),
        ),
        const LayoutRect(left: 4, top: 8, width: 40, height: 20),
      );
    });

    test('contains points on its boundary', () {
      const rect = LayoutRect(left: 0, top: 0, width: 10, height: 10);
      expect(rect.contains(const LayoutPoint(0, 0)), isTrue);
      expect(rect.contains(const LayoutPoint(10, 10)), isTrue);
      expect(rect.contains(const LayoutPoint(11, 10)), isFalse);
    });

    test('rejects invalid geometry when validated', () {
      expect(
        () => const LayoutRect(
          left: 0,
          top: 0,
          width: -1,
          height: 10,
        ).validated(),
        throwsArgumentError,
      );
    });
  });
}

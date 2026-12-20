import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('DigitLevelDescriptor', () {
    test('validates stable identity, plan bounds and absolute elevation', () {
      const level = DigitLevelDescriptor(
        id: 'level-01',
        label: 'Ground floor',
        planBounds: DigitRect(
          left: 2,
          top: 3,
          width: 40,
          height: 25,
        ),
        elevation: 1.2,
      );

      expect(level.validated(), same(level));
      expect(level.planBounds.right, 42);
      expect(level.elevation, 1.2);
    });

    test('rejects blank identity, invalid extents and non-finite elevation', () {
      const bounds = DigitRect(
        left: 0,
        top: 0,
        width: 10,
        height: 10,
      );
      expect(
        () => const DigitLevelDescriptor(
          id: ' ',
          label: 'Ground',
          planBounds: bounds,
          elevation: 0,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitLevelDescriptor(
          id: 'ground',
          label: 'Ground',
          planBounds: DigitRect(
            left: 0,
            top: 0,
            width: 0,
            height: 10,
          ),
          elevation: 0,
        ).validated(),
        throwsArgumentError,
      );
      expect(
        () => const DigitLevelDescriptor(
          id: 'ground',
          label: 'Ground',
          planBounds: bounds,
          elevation: double.infinity,
        ).validated(),
        throwsArgumentError,
      );
    });
  });

  group('DigitLevelVisibility', () {
    const levels = [
      DigitLevelDescriptor(
        id: 'ground',
        label: 'Ground',
        planBounds: DigitRect(
          left: 0,
          top: 0,
          width: 20,
          height: 20,
        ),
        elevation: 0,
      ),
      DigitLevelDescriptor(
        id: 'mezzanine',
        label: 'Mezzanine',
        planBounds: DigitRect(
          left: 0,
          top: 0,
          width: 20,
          height: 20,
        ),
        elevation: 3.5,
      ),
    ];

    test('null means all levels and keeps unscoped nodes visible', () {
      final visibility = DigitLevelVisibility();

      expect(visibility.isVisible('ground'), isTrue);
      expect(visibility.isVisible('mezzanine'), isTrue);
      expect(visibility.isVisible(null), isTrue);
      expect(visibility.validatedAgainst(levels), same(visibility));
    });

    test('empty set hides level-scoped nodes but not global nodes', () {
      final visibility = DigitLevelVisibility(visibleLevelIds: {});

      expect(visibility.isVisible('ground'), isFalse);
      expect(visibility.isVisible('unknown'), isFalse);
      expect(visibility.isVisible(null), isTrue);
      expect(visibility.validatedAgainst(levels), same(visibility));
    });

    test('filters by stable ID and copies caller-owned visibility sets', () {
      final selected = {'mezzanine'};
      final visibility = DigitLevelVisibility(visibleLevelIds: selected);
      selected.add('ground');

      expect(visibility.isVisible('mezzanine'), isTrue);
      expect(visibility.isVisible('ground'), isFalse);
      expect(visibility.isVisible(null), isTrue);
    });

    test('rejects duplicate declarations and unknown visible IDs', () {
      expect(
        () => DigitLevelVisibility().validatedAgainst([
          levels.first,
          levels.first,
        ]),
        throwsArgumentError,
      );
      expect(
        () => DigitLevelVisibility(
          visibleLevelIds: {'basement'},
        ).validatedAgainst(levels),
        throwsArgumentError,
      );
    });
  });
}

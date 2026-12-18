import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_core/digit_editor_core.dart';
import 'package:test/test.dart';

void main() {
  const original = LayoutRect(left: 10, top: 20, width: 100, height: 80);

  group('resizeLayoutRect', () {
    test('top-left keeps the opposite corner fixed', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.topLeft,
        deltaX: 10,
        deltaY: 5,
      );
      expect(result, const LayoutRect(
        left: 20, top: 25, width: 90, height: 75,
      ));
      expect(result.right, original.right);
      expect(result.bottom, original.bottom);
    });

    test('top-right keeps bottom-left fixed', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.topRight,
        deltaX: 20,
        deltaY: 10,
      );
      expect(result, const LayoutRect(
        left: 10, top: 30, width: 120, height: 70,
      ));
    });

    test('bottom-left keeps top-right fixed', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.bottomLeft,
        deltaX: 10,
        deltaY: 20,
      );
      expect(result, const LayoutRect(
        left: 20, top: 20, width: 90, height: 100,
      ));
    });

    test('bottom-right keeps top-left fixed', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.bottomRight,
        deltaX: 20,
        deltaY: 10,
      );
      expect(result, const LayoutRect(
        left: 10, top: 20, width: 120, height: 90,
      ));
    });

    test('enforces minimum and maximum dimensions', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.bottomRight,
        deltaX: 500,
        deltaY: 500,
        constraints: const LayoutResizeConstraints(
          minWidth: 24,
          minHeight: 18,
          maxWidth: 140,
          maxHeight: 110,
        ),
      );
      expect(result.width, 140);
      expect(result.height, 110);
      final minimum = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.bottomRight,
        deltaX: -500,
        deltaY: -500,
        constraints: const LayoutResizeConstraints(
          minWidth: 24,
          minHeight: 18,
        ),
      );
      expect(minimum.width, 24);
      expect(minimum.height, 18);
    });

    test('snaps dragged edges while preserving the opposite corner', () {
      final result = resizeLayoutRect(
        original: original,
        handle: LayoutResizeHandle.bottomRight,
        deltaX: 13,
        deltaY: 17,
        snapSettings: LayoutSnapSettings(gridSize: 10),
      );
      expect(result.right, 120);
      expect(result.bottom, 120);
      expect(result.left, original.left);
      expect(result.top, original.top);
    });

    test('rejects invalid constraints and non-finite deltas', () {
      expect(
        () => resizeLayoutRect(
          original: original,
          handle: LayoutResizeHandle.bottomRight,
          deltaX: double.nan,
          deltaY: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => resizeLayoutRect(
          original: original,
          handle: LayoutResizeHandle.bottomRight,
          deltaX: 0,
          deltaY: 0,
          constraints: const LayoutResizeConstraints(minWidth: 0),
        ),
        throwsArgumentError,
      );
    });
  });
}

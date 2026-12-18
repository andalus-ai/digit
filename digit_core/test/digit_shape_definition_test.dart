import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  test('validates normalized vector paths', () {
    final shape = LayoutShapeDefinition(
      reference: const DigitAssetVersionReference(assetId: 'shape-chair', version: 1),
      displayName: 'Chair',
      commands: const [
        LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0.1, y1: 0.1),
        LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 0.9, y1: 0.1),
        LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 0.9, y1: 0.9),
        LayoutPathCommand(operation: LayoutPathOperation.close),
      ],
    );
    expect(shape.validated(), same(shape));
  });

  test('rejects invalid path coordinates and malformed command arity', () {
    final invalidCoordinate = LayoutPathCommand(
      operation: LayoutPathOperation.lineTo,
      x1: 1.2,
      y1: 0.5,
    );
    expect(invalidCoordinate.validate, throwsArgumentError);
    final extraCoordinate = LayoutPathCommand(
      operation: LayoutPathOperation.close,
      x1: 0.5,
    );
    expect(extraCoordinate.validate, throwsArgumentError);
  });

  test('requires shape paths to begin with moveTo', () {
    final shape = LayoutShapeDefinition(
      reference: const DigitAssetVersionReference(assetId: 'shape-bad', version: 1),
      displayName: 'Bad shape',
      commands: const [
        LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 0.5, y1: 0.5),
      ],
    );
    expect(shape.validated, throwsArgumentError);
  });

  test('validates composite parts and normalized bounds', () {
    final composite = LayoutCompositeShapeDefinition(
      reference: const DigitAssetVersionReference(assetId: 'furniture-booth', version: 1),
      displayName: 'Booth',
      parts: const [
        LayoutShapePart(
          shape: DigitAssetVersionReference(assetId: 'shape-seat', version: 1),
          left: 0,
          top: 0,
          width: 1,
          height: 0.4,
        ),
        LayoutShapePart(
          shape: DigitAssetVersionReference(assetId: 'shape-back', version: 1),
          left: 0,
          top: 0.4,
          width: 1,
          height: 0.6,
        ),
      ],
    );
    expect(composite.validated(), same(composite));
    expect(
      () => const LayoutShapePart(
        shape: DigitAssetVersionReference(assetId: 'shape', version: 1),
        left: 0.8,
        top: 0,
        width: 0.4,
        height: 1,
      ).validate(),
      throwsArgumentError,
    );
  });
}

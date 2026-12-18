import '../geometry.dart';
import '../digit_element.dart';
import '../digit_schema.dart';
import 'digit_generator.dart';

/// Generates rows of parking spots separated by drive lanes, with a
/// periodic accessible spot.
class ParkingLotGenerator implements LayoutGenerator {
  const ParkingLotGenerator();

  @override
  String get id => 'parking.rows';

  @override
  String get label => 'Parking Rows';

  @override
  String get description => 'Generates rows of parking spots separated by drive lanes.';

  @override
  List<GeneratorParam> get parameters => const [
        GeneratorParam(key: 'rows', label: 'Rows', type: GeneratorParamType.integer, defaultValue: 4, min: 1, max: 30),
        GeneratorParam(key: 'spotsPerRow', label: 'Spots per row', type: GeneratorParamType.integer, defaultValue: 12, min: 1, max: 60),
        GeneratorParam(key: 'spotWidth', label: 'Spot width (m)', type: GeneratorParamType.decimal, defaultValue: 2.5, min: 2.0, max: 4.0),
        GeneratorParam(key: 'spotDepth', label: 'Spot depth (m)', type: GeneratorParamType.decimal, defaultValue: 5.0, min: 3.5, max: 7.0),
        GeneratorParam(key: 'laneWidth', label: 'Drive lane width (m)', type: GeneratorParamType.decimal, defaultValue: 6.0, min: 4.0, max: 10.0),
        GeneratorParam(key: 'accessibleEvery', label: 'Accessible spot every N (0 = none)', type: GeneratorParamType.integer, defaultValue: 10, min: 0, max: 50),
      ];

  @override
  LayoutSchema generate(LayoutSchema base, Map<String, num> params) {
    final rows = params['rows']!.toInt();
    final spotsPerRow = params['spotsPerRow']!.toInt();
    final spotWidth = params['spotWidth']!.toDouble();
    final spotDepth = params['spotDepth']!.toDouble();
    final laneWidth = params['laneWidth']!.toDouble();
    final accessibleEvery = params['accessibleEvery']!.toInt();
    const margin = 2.0;

    final ids = IdSequence();
    final elements = <LayoutElement>[];

    for (var row = 0; row < rows; row++) {
      final rowY = margin + row * (spotDepth + laneWidth);
      for (var s = 0; s < spotsPerRow; s++) {
        final spotNumber = s + 1;
        final isAccessible = accessibleEvery > 0 && spotNumber % accessibleEvery == 0;
        final spotX = margin + s * spotWidth;

        elements.add(LayoutElement(
          id: ids.next('spot'),
          typeId: isAccessible ? 'accessible_spot' : 'parking_spot',
          label: 'P${row + 1}-$spotNumber',
          position: Point2D(spotX + spotWidth / 2, rowY + spotDepth / 2),
          size: Size2D(spotWidth * 0.92, spotDepth * 0.94),
        ));
      }
    }

    final width = margin * 2 + spotsPerRow * spotWidth;
    final depth = margin * 2 + rows * (spotDepth + laneWidth);

    return base.copyWith(
      canvasSize: Size2D(width, depth),
      elements: elements,
      updatedAt: DateTime.now(),
    );
  }
}

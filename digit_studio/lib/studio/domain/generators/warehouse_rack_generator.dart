import '../geometry.dart';
import '../digit_element.dart';
import '../digit_schema.dart';
import 'digit_generator.dart';

/// Generates parallel rows of storage racks separated by aisles, each rack
/// split into individually placeable bays (children of the rack).
class WarehouseRackGenerator implements LayoutGenerator {
  const WarehouseRackGenerator();

  @override
  String get id => 'warehouse.racks';

  @override
  String get label => 'Rack Aisles';

  @override
  String get description =>
      'Generates parallel rows of storage racks separated by aisles, each rack split into bays.';

  @override
  List<GeneratorParam> get parameters => const [
        GeneratorParam(key: 'rows', label: 'Rows of racks', type: GeneratorParamType.integer, defaultValue: 3, min: 1, max: 20),
        GeneratorParam(key: 'racksPerRow', label: 'Racks per row', type: GeneratorParamType.integer, defaultValue: 4, min: 1, max: 30),
        GeneratorParam(key: 'baysPerRack', label: 'Bays per rack', type: GeneratorParamType.integer, defaultValue: 4, min: 1, max: 12),
        GeneratorParam(key: 'aisleWidth', label: 'Aisle width (m)', type: GeneratorParamType.decimal, defaultValue: 3, min: 1.5, max: 8),
        GeneratorParam(key: 'rackDepth', label: 'Rack depth (m)', type: GeneratorParamType.decimal, defaultValue: 1.2, min: 0.6, max: 3),
      ];

  @override
  LayoutSchema generate(LayoutSchema base, Map<String, num> params) {
    final rows = params['rows']!.toInt();
    final racksPerRow = params['racksPerRow']!.toInt();
    final baysPerRack = params['baysPerRack']!.toInt();
    final aisleWidth = params['aisleWidth']!.toDouble();
    final rackDepth = params['rackDepth']!.toDouble();

    const bayWidth = 1.0;
    const rowGap = 1.0; // gap between adjacent racks within a row
    const margin = 2.0;
    final rackWidth = bayWidth * baysPerRack;

    final ids = IdSequence();
    final elements = <LayoutElement>[];

    for (var row = 0; row < rows; row++) {
      final rowY = margin + row * (rackDepth + aisleWidth);
      for (var r = 0; r < racksPerRow; r++) {
        final rackX = margin + r * (rackWidth + rowGap);
        final rackId = ids.next('rack');

        elements.add(LayoutElement(
          id: rackId,
          typeId: 'rack',
          label: 'Rack ${row + 1}-${r + 1}',
          position: Point2D(rackX + rackWidth / 2, rowY + rackDepth / 2),
          size: Size2D(rackWidth, rackDepth),
        ));

        for (var b = 0; b < baysPerRack; b++) {
          elements.add(LayoutElement(
            id: ids.next('bay'),
            typeId: 'bay',
            label: 'B${b + 1}',
            position: Point2D(rackX + bayWidth * b + bayWidth / 2, rowY + rackDepth / 2),
            size: Size2D(bayWidth * 0.9, rackDepth * 0.8),
            parentId: rackId,
          ));
        }
      }
    }

    final width = margin * 2 + racksPerRow * (rackWidth + rowGap);
    final depth = margin * 2 + rows * (rackDepth + aisleWidth);

    return base.copyWith(
      canvasSize: Size2D(width, depth),
      elements: elements,
      updatedAt: DateTime.now(),
    );
  }
}

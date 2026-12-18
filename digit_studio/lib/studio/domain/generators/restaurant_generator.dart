import 'dart:math' as math;

import '../geometry.dart';
import '../digit_element.dart';
import '../digit_schema.dart';
import 'digit_generator.dart';

/// Generates a grid of dining tables, each with chairs arranged evenly
/// around it.
class RestaurantFloorGenerator implements LayoutGenerator {
  const RestaurantFloorGenerator();

  @override
  String get id => 'restaurant.tables';

  @override
  String get label => 'Dining Floor';

  @override
  String get description => 'Generates a grid of dining tables with surrounding chairs.';

  @override
  List<GeneratorParam> get parameters => const [
        GeneratorParam(key: 'rows', label: 'Rows of tables', type: GeneratorParamType.integer, defaultValue: 3, min: 1, max: 15),
        GeneratorParam(key: 'columns', label: 'Tables per row', type: GeneratorParamType.integer, defaultValue: 4, min: 1, max: 15),
        GeneratorParam(key: 'seatsPerTable', label: 'Seats per table', type: GeneratorParamType.integer, defaultValue: 4, min: 2, max: 8),
        GeneratorParam(key: 'spacing', label: 'Table spacing (m)', type: GeneratorParamType.decimal, defaultValue: 2.5, min: 1.8, max: 5),
      ];

  @override
  LayoutSchema generate(LayoutSchema base, Map<String, num> params) {
    final rows = params['rows']!.toInt();
    final columns = params['columns']!.toInt();
    final seats = params['seatsPerTable']!.toInt();
    final spacing = params['spacing']!.toDouble();
    const margin = 3.0;
    const tableSize = 1.2;

    final tableTypeId = seats <= 2 ? 'table_2' : (seats <= 4 ? 'table_4' : 'table_6');

    final ids = IdSequence();
    final elements = <LayoutElement>[];

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < columns; col++) {
        final center = Point2D(
          margin + col * spacing + spacing / 2,
          margin + row * spacing + spacing / 2,
        );
        final tableId = ids.next('table');

        elements.add(LayoutElement(
          id: tableId,
          typeId: tableTypeId,
          label: 'T${row * columns + col + 1}',
          position: center,
          size: const Size2D(tableSize, tableSize),
          properties: {'seats': seats},
        ));

        final radius = tableSize * 0.9;
        for (var s = 0; s < seats; s++) {
          final angle = (2 * math.pi / seats) * s;
          elements.add(LayoutElement(
            id: ids.next('chair'),
            typeId: 'chair',
            label: '',
            position: Point2D(
              center.x + radius * math.cos(angle),
              center.y + radius * math.sin(angle),
            ),
            size: const Size2D(0.45, 0.45),
            parentId: tableId,
          ));
        }
      }
    }

    final width = margin * 2 + columns * spacing;
    final depth = margin * 2 + rows * spacing;

    return base.copyWith(
      canvasSize: Size2D(width, depth),
      elements: elements,
      updatedAt: DateTime.now(),
    );
  }
}

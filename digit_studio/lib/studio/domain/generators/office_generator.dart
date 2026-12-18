import 'dart:math' as math;

import '../geometry.dart';
import '../digit_element.dart';
import '../digit_schema.dart';
import 'digit_generator.dart';

/// Generates a grid of open-plan desks with an optional row of meeting
/// rooms along the far edge.
class OfficeFloorGenerator implements LayoutGenerator {
  const OfficeFloorGenerator();

  @override
  String get id => 'office.desks';

  @override
  String get label => 'Open-plan Desks';

  @override
  String get description => 'Generates a grid of desks with an optional row of meeting rooms.';

  @override
  List<GeneratorParam> get parameters => const [
        GeneratorParam(key: 'rows', label: 'Desk rows', type: GeneratorParamType.integer, defaultValue: 4, min: 1, max: 20),
        GeneratorParam(key: 'columns', label: 'Desks per row', type: GeneratorParamType.integer, defaultValue: 6, min: 1, max: 20),
        GeneratorParam(key: 'deskSpacing', label: 'Desk spacing (m)', type: GeneratorParamType.decimal, defaultValue: 1.6, min: 1.2, max: 3),
        GeneratorParam(key: 'meetingRooms', label: 'Meeting rooms', type: GeneratorParamType.integer, defaultValue: 2, min: 0, max: 8),
      ];

  @override
  LayoutSchema generate(LayoutSchema base, Map<String, num> params) {
    final rows = params['rows']!.toInt();
    final columns = params['columns']!.toInt();
    final spacing = params['deskSpacing']!.toDouble();
    final meetingRooms = params['meetingRooms']!.toInt();
    const margin = 2.5;
    const deskSize = Size2D(1.4, 0.7);

    final ids = IdSequence();
    final elements = <LayoutElement>[];

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < columns; col++) {
        elements.add(LayoutElement(
          id: ids.next('desk'),
          typeId: 'desk',
          label: 'Desk ${row * columns + col + 1}',
          position: Point2D(
            margin + col * spacing + spacing / 2,
            margin + row * spacing + spacing / 2,
          ),
          size: deskSize,
        ));
      }
    }

    final deskAreaWidth = margin * 2 + columns * spacing;
    final deskAreaDepth = margin * 2 + rows * spacing;

    const roomWidth = 4.0;
    const roomDepth = 3.5;
    for (var m = 0; m < meetingRooms; m++) {
      elements.add(LayoutElement(
        id: ids.next('room'),
        typeId: 'meeting_room',
        label: 'Meeting Room ${m + 1}',
        position: Point2D(
          margin + roomWidth / 2 + m * (roomWidth + 1.0),
          deskAreaDepth + roomDepth / 2 + 1.5,
        ),
        size: const Size2D(roomWidth, roomDepth),
      ));
    }

    final totalDepth = meetingRooms > 0 ? deskAreaDepth + roomDepth + 3.0 : deskAreaDepth;
    final totalWidth = meetingRooms > 0
        ? math.max(deskAreaWidth, margin * 2 + meetingRooms * (roomWidth + 1.0))
        : deskAreaWidth;

    return base.copyWith(
      canvasSize: Size2D(totalWidth, totalDepth),
      elements: elements,
      updatedAt: DateTime.now(),
    );
  }
}

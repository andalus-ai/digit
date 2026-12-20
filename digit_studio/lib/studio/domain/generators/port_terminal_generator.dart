import 'dart:math' as math;

import '../geometry.dart';
import '../digit_element.dart';
import '../digit_schema.dart';
import 'digit_generator.dart';

/// Generates a container yard made of yard blocks (each split into
/// container slots), a row of quay cranes and a berth line.
class PortTerminalYardGenerator implements LayoutGenerator {
  const PortTerminalYardGenerator();

  @override
  String get id => 'port_terminal.yard';

  @override
  String get label => 'Container Yard';

  @override
  String get description => 'Generates yard blocks of container slots, quay cranes and berths.';

  @override
  List<GeneratorParam> get parameters => const [
        GeneratorParam(key: 'yardBlocks', label: 'Yard blocks', type: GeneratorParamType.integer, defaultValue: 3, min: 1, max: 12),
        GeneratorParam(key: 'baysPerBlock', label: 'Bays per block', type: GeneratorParamType.integer, defaultValue: 10, min: 2, max: 40),
        GeneratorParam(key: 'rowsPerBlock', label: 'Rows per block', type: GeneratorParamType.integer, defaultValue: 6, min: 1, max: 12),
        GeneratorParam(key: 'craneCount', label: 'Quay cranes', type: GeneratorParamType.integer, defaultValue: 3, min: 0, max: 10),
        GeneratorParam(key: 'berthCount', label: 'Berths', type: GeneratorParamType.integer, defaultValue: 1, min: 0, max: 5),
      ];

  @override
  LayoutSchema generate(LayoutSchema base, Map<String, num> params) {
    final yardBlocks = params['yardBlocks']!.toInt();
    final baysPerBlock = params['baysPerBlock']!.toInt();
    final rowsPerBlock = params['rowsPerBlock']!.toInt();
    final craneCount = params['craneCount']!.toInt();
    final berthCount = params['berthCount']!.toInt();

    const bayLength = 6.0;
    const rowWidth = 2.6;
    const blockGap = 10.0; // travel lane between blocks
    const margin = 4.0;
    const berthZoneDepth = 25.0;

    final blockWidth = bayLength * baysPerBlock;
    final blockDepth = rowWidth * rowsPerBlock;

    final ids = IdSequence();
    final elements = <LayoutElement>[];

    for (var b = 0; b < yardBlocks; b++) {
      final blockX = margin + b * (blockWidth + blockGap);
      final blockY = margin + berthZoneDepth;
      final blockId = ids.next('block');

      elements.add(LayoutElement(
        id: blockId,
        typeId: 'yard_block',
        label: 'Block ${String.fromCharCode(65 + b % 26)}',
        position: Point2D(blockX + blockWidth / 2, blockY + blockDepth / 2),
        size: Size2D(blockWidth, blockDepth),
      ));

      for (var row = 0; row < rowsPerBlock; row++) {
        for (var bay = 0; bay < baysPerBlock; bay++) {
          elements.add(LayoutElement(
            id: ids.next('slot'),
            typeId: 'container_slot',
            label: '',
            position: Point2D(
              blockX + bay * bayLength + bayLength / 2,
              blockY + row * rowWidth + rowWidth / 2,
            ),
            size: Size2D(bayLength * 0.9, rowWidth * 0.85),
            parentId: blockId,
          ));
        }
      }
    }

    final yardWidth = margin * 2 + yardBlocks * blockWidth + math.max(0, yardBlocks - 1) * blockGap;

    for (var c = 0; c < craneCount; c++) {
      elements.add(LayoutElement(
        id: ids.next('crane'),
        typeId: 'crane',
        label: 'QC-${c + 1}',
        position: Point2D(
          margin + (c + 0.5) * (yardWidth - margin * 2) / math.max(1, craneCount),
          margin + 4,
        ),
        size: const Size2D(8, 8),
      ));
    }

    for (var berth = 0; berth < berthCount; berth++) {
      final berthWidth = (yardWidth - margin * 2) / math.max(1, berthCount);
      elements.add(LayoutElement(
        id: ids.next('berth'),
        typeId: 'berth',
        label: 'Berth ${berth + 1}',
        position: Point2D(margin + (berth + 0.5) * berthWidth, margin + 14),
        size: Size2D(berthWidth * 0.9, 12),
      ));
    }

    final yardDepth = margin * 2 + berthZoneDepth + blockDepth;

    return base.copyWith(
      canvasSize: Size2D(yardWidth, yardDepth),
      elements: elements,
      updatedAt: DateTime.now(),
    );
  }
}

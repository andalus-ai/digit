import 'package:digit_studio/digit_studio.dart';
import 'package:alhambra_digit_studio_3d/digit_studio_3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitStudio3DSceneMapper', () {
    test('converts top-left plan footprints to center-based Y-up scene boxes', () {
      final schema = LayoutSchema(
        id: 'restaurant-01',
        name: 'Restaurant',
        domainType: 'restaurant',
        canvasSize: const Size2D(width: 40, depth: 30),
        gridSize: 0.5,
        updatedAt: DateTime.utc(2026, 12, 20),
        elements: const [
          LayoutElement(
            id: 'table-01',
            typeId: 'restaurant.table',
            label: 'Table 01',
            position: Point2D(8, 12),
            rotationDeg: 37,
            size: Size2D(width: 2, depth: 1),
          ),
        ],
      );

      final scene = DigitStudio3DSceneMapper.fromLayout(schema);

      expect(scene.boxes, hasLength(1));
      expect(scene.levels, hasLength(1));
      expect(scene.boxes.single.id, 'table-01');
      expect(scene.boxes.single.centerX, 9);
      expect(scene.boxes.single.centerY, -12.5);
      expect(scene.boxes.single.width, 2);
      expect(scene.boxes.single.depth, 1);
      expect(scene.boxes.single.rotationDeg, -37);
      expect(
        scene.boxes.single.height,
        DigitStudio3DSceneMapper.previewExtrusion,
      );
      expect(scene.boxes.single.levelId, scene.levels.single.id);
      expect(scene.levels.single.centerX, 20);
      expect(scene.levels.single.centerY, -15);
      expect(scene.levels.single.width, 40);
      expect(scene.levels.single.depth, 30);
      expect(scene.levels.single.elevation, 0);
    });

    test('maps an empty layout to a valid empty ground-level scene', () {
      final schema = LayoutSchema(
        id: 'empty-layout',
        name: 'Empty',
        domainType: 'warehouse',
        canvasSize: const Size2D(width: 10, depth: 8),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 20),
        elements: const [],
      );

      final scene = DigitStudio3DSceneMapper.fromLayout(schema);

      expect(scene.boxes, isEmpty);
      expect(scene.levels.single.id, 'studio-ground-empty-layout');
      expect(scene.levels.single.centerY, -4);
    });
  });
}

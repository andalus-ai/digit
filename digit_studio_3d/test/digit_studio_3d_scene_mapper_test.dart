import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_studio_3d/digit_studio_3d.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitStudio3DSceneMapper', () {
    test(
      'converts top-left plan footprints to center-based Y-up scene boxes',
      () {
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
      },
    );

    test('maps host-owned level elevation and stable membership', () {
      final schema = LayoutSchema(
        id: 'multi-level',
        name: 'Warehouse',
        domainType: 'warehouse',
        canvasSize: const Size2D(width: 50, depth: 40),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 20),
        elements: const [
          LayoutElement(
            id: 'rack-upper',
            typeId: 'rack',
            label: 'Upper rack',
            position: Point2D(5, 7),
            size: Size2D(width: 4, depth: 2),
          ),
        ],
      );
      const levels = [
        DigitLevelDescriptor(
          id: 'ground',
          label: 'Ground',
          planBounds: DigitRect(
            left: 0,
            top: 0,
            width: 50,
            height: 40,
          ),
          elevation: 0,
        ),
        DigitLevelDescriptor(
          id: 'mezzanine',
          label: 'Mezzanine',
          planBounds: DigitRect(
            left: 2,
            top: 3,
            width: 30,
            height: 20,
          ),
          elevation: 4.25,
        ),
      ];

      final scene = DigitStudio3DSceneMapper.fromLayout(
        schema,
        levels: levels,
        levelIdForElement: (id) => id == 'rack-upper' ? 'mezzanine' : null,
      );

      expect(scene.levels, hasLength(2));
      expect(scene.levels.last.id, 'mezzanine');
      expect(scene.levels.last.elevation, 4.25);
      expect(scene.levels.last.centerX, 17);
      expect(scene.levels.last.centerY, -13);
      expect(scene.boxes.single.levelId, 'mezzanine');
      expect(scene.boxes.single.elevation, 4.25);
    });

    test('rejects an element mapped to an undeclared level', () {
      final schema = LayoutSchema(
        id: 'invalid-level',
        name: 'Invalid',
        domainType: 'warehouse',
        canvasSize: const Size2D(width: 10, depth: 10),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 20),
        elements: const [
          LayoutElement(
            id: 'rack-01',
            typeId: 'rack',
            label: 'Rack 01',
            position: Point2D(1, 1),
            size: Size2D(width: 2, depth: 2),
          ),
        ],
      );
      const levels = [
        DigitLevelDescriptor(
          id: 'ground',
          label: 'Ground',
          planBounds: DigitRect(
            left: 0,
            top: 0,
            width: 10,
            height: 10,
          ),
          elevation: 0,
        ),
      ];

      expect(
        () => DigitStudio3DSceneMapper.fromLayout(
          schema,
          levels: levels,
          levelIdForElement: (_) => 'unknown',
        ),
        throwsArgumentError,
      );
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

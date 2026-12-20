import 'dart:convert';
import 'dart:math' as math;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  group('Digit Studio domain presets', () {
    test('includes the first and planned reusable domains', () {
      final ids = DomainPresets.all.map((preset) => preset.id).toSet();

      expect(
        ids,
        containsAll([
          'restaurant',
          'warehouse',
          'parking',
          'office',
          'port_terminal',
        ]),
      );
    });
  });

  group('LayoutSchema serialization', () {
    test('round-trips stable element identity and domain properties', () {
      final schema = LayoutSchema(
        id: 'layout-test',
        name: 'Warehouse A',
        domainType: 'warehouse',
        canvasSize: const Size2D(60, 40),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 18),
        elements: const [
          LayoutElement(
            id: 'rack-01',
            typeId: 'rack',
            label: 'Rack 01',
            position: Point2D(4, 8),
            size: Size2D(10, 1.2),
            properties: {'capacity': 24},
          ),
        ],
      );

      final decoded = LayoutSchema.fromJson(schema.toJson());

      expect(decoded.id, schema.id);
      expect(decoded.domainType, 'warehouse');
      expect(decoded.elements.single.id, 'rack-01');
      expect(decoded.elements.single.properties['capacity'], 24);
    });
  });

  group('Studio level visibility state', () {
    test('changes visibility without document history or selection mutation', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(studioControllerProvider.notifier);
      final before = container.read(studioControllerProvider);

      controller.setVisibleLevelIds({'mezzanine'});

      final after = container.read(studioControllerProvider);
      expect(after.visibleLevelIds, {'mezzanine'});
      expect(after.schema, same(before.schema));
      expect(after.selectedIds, before.selectedIds);
      expect(after.canUndo, before.canUndo);

      controller.setVisibleLevelIds(null);
      expect(
        container.read(studioControllerProvider).visibleLevelIds,
        isNull,
      );
    });
  });

  testWidgets('isometric taps select the projected stable element ID', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'isometric-hit-test',
      name: 'Isometric hit test',
      domainType: 'restaurant',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 20),
      elements: const [
        LayoutElement(
          id: 'table-iso-01',
          typeId: 'table_2',
          label: 'Table',
          position: Point2D(4, 3),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    controller.importJson(jsonEncode(schema.toJson()));
    final beforeSchema = container.read(studioControllerProvider).schema;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: StudioScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Isometric'));
    await tester.pumpAndSettle();

    final painterFinder = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter.toString().contains('_IsometricLayoutPainter'),
    );
    expect(painterFinder, findsOneWidget);
    final painterOrigin = tester.getTopLeft(painterFinder);
    final projection = DigitIsometricProjection();
    final projected = [
      projection.project(x: 0, y: 0),
      projection.project(x: 12, y: 0),
      projection.project(x: 12, y: 8),
      projection.project(x: 0, y: 8),
      for (final corner in [
        (4.0, 3.0),
        (6.0, 3.0),
        (6.0, 4.5),
        (4.0, 4.5),
      ]) ...[
        projection.project(x: corner.$1, y: corner.$2),
        projection.project(x: corner.$1, y: corner.$2, elevation: 0.6),
      ],
    ];
    final minX = projected.map((point) => point.x).reduce((a, b) => a < b ? a : b);
    final maxX = projected.map((point) => point.x).reduce((a, b) => a > b ? a : b);
    final minY = projected.map((point) => point.y).reduce((a, b) => a < b ? a : b);
    final maxY = projected.map((point) => point.y).reduce((a, b) => a > b ? a : b);
    final contentWidth = maxX - minX;
    final contentHeight = maxY - minY;
    const canvasSize = Size(240, 160);
    const padding = 28.0;
    final scale = math.min(
      (canvasSize.width - padding * 2) / contentWidth,
      (canvasSize.height - padding * 2) / contentHeight,
    ).toDouble();
    final offset = Offset(
      (canvasSize.width - contentWidth * scale) / 2 - minX * scale,
      (canvasSize.height - contentHeight * scale) / 2 - minY * scale,
    );
    final target = projection.project(x: 5, y: 3.75, elevation: 0.6);
    final tapPoint = painterOrigin + Offset(target.x * scale, target.y * scale) + offset;
    await tester.tapAt(tapPoint);
    await tester.pump();

    final state = container.read(studioControllerProvider);
    expect(state.selectedIds, {'table-iso-01'});
    expect(state.schema, same(beforeSchema));
    expect(state.canUndo, isFalse);
  });

  group('LayoutBackendConfig', () {
    test('normalizes the base URL path for relative resource resolution', () {
      final config = LayoutBackendConfig(
        baseUrl: Uri.parse('https://example.test/api/layouts'),
      );

      expect(config.baseUrl.toString(), 'https://example.test/api/layouts/');
      expect(
        config.baseUrl.resolve('layout-1').toString(),
        'https://example.test/api/layouts/layout-1',
      );
    });

    test('rejects non-http schemes', () {
      expect(
        () => LayoutBackendConfig(baseUrl: Uri.parse('file:///tmp/layouts')),
        throwsArgumentError,
      );
    });
  });
}

import 'dart:convert';
import 'dart:math' as math;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {

  testWidgets(
    'host level configuration updates cancel gestures without resetting view or selection',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(studioControllerProvider.notifier);
      final schema = LayoutSchema(
        id: 'host-config-lifecycle',
        name: 'Host config lifecycle',
        domainType: 'warehouse',
        canvasSize: const Size2D(12, 8),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 21),
        elements: const [
          LayoutElement(
            id: 'stable-rack',
            typeId: 'rack',
            label: 'Stable rack',
            position: Point2D(4, 3),
            size: Size2D(2, 1.5),
          ),
        ],
      );
      controller.importJson(jsonEncode(schema.toJson()));
      final initialCanUndo = container.read(studioControllerProvider).canUndo;
      controller.selectOnly('stable-rack');
      final screenKey = GlobalKey();
      final initialLevel = DigitLevelDescriptor(
        id: 'ground',
        label: 'Ground',
        planBounds: const DigitRect(
          left: 0,
          top: 0,
          width: 12,
          height: 8,
        ),
        elevation: 0,
      );

      Widget buildScreen(DigitLevelDescriptor level) {
        return UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: StudioScreen(
              key: screenKey,
              levels: [level],
              levelIdForElement: (_) => 'ground',
            ),
          ),
        );
      }

      await tester.pumpWidget(buildScreen(initialLevel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Isometric'));
      await tester.pumpAndSettle();

      final painterFinder = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter.toString().contains('_IsometricLayoutPainter'),
      );
      final canvasRect = tester.getRect(painterFinder);
      final start = canvasRect.topLeft + const Offset(18, 18);
      final end = canvasRect.topLeft + const Offset(110, 90);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 250));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('digit-canvas-marquee-overlay')),
        findsOneWidget,
      );

      final updatedLevel = DigitLevelDescriptor(
        id: 'ground',
        label: 'Ground (revised)',
        planBounds: const DigitRect(
          left: 0,
          top: 0,
          width: 12,
          height: 8,
        ),
        elevation: 0.5,
      );
      await tester.pumpWidget(buildScreen(updatedLevel));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('digit-canvas-marquee-overlay')),
        findsNothing,
      );
      expect(painterFinder, findsOneWidget);
      expect(
        container.read(studioControllerProvider).selectedIds,
        {'stable-rack'},
      );
      final currentPosition =
          container.read(studioControllerProvider).schema.elements.single.position;
      expect(currentPosition.x, schema.elements.single.position.x);
      expect(currentPosition.y, schema.elements.single.position.y);
      expect(container.read(studioControllerProvider).canUndo, initialCanUndo);

      await gesture.cancel();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
    },
  );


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
    final initialCanUndo = container.read(studioControllerProvider).canUndo;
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
    final canvasSize = tester.getSize(painterFinder);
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
    expect(state.canUndo, initialCanUndo);
  });


  testWidgets('Shift-drag marquee selects projected top faces and adds to selection', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'isometric-marquee-widget',
      name: 'Isometric marquee',
      domainType: 'restaurant',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 20),
      elements: const [
        LayoutElement(
          id: 'table-iso-01',
          typeId: 'table_2',
          label: 'Table 01',
          position: Point2D(2, 2),
          size: Size2D(2, 1.5),
        ),
        LayoutElement(
          id: 'table-iso-02',
          typeId: 'table_2',
          label: 'Table 02',
          position: Point2D(8, 5),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    controller.importJson(jsonEncode(schema.toJson()));
    controller.selectOnly('table-iso-02');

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
    final origin = tester.getTopLeft(painterFinder);
    final projection = DigitIsometricProjection();
    final elements = schema.elements;
    final geometries = elements
        .map(
          (element) => DigitIsometricElementGeometry.fromElement(
            element,
            projection: projection,
          ),
        )
        .toList(growable: false);
    final bounds = <DigitProjectedPoint>[
      projection.project(x: 0, y: 0),
      projection.project(x: 12, y: 0),
      projection.project(x: 12, y: 8),
      projection.project(x: 0, y: 8),
      for (final geometry in geometries) ...geometry.bottom,
      for (final geometry in geometries) ...geometry.top,
    ];
    final transform = DigitIsometricViewportTransform.fit(
      points: bounds,
      width: tester.getSize(painterFinder).width,
      height: tester.getSize(painterFinder).height,
    );
    final firstTop = geometries.first.top
        .map(transform.projectedToViewport)
        .toList(growable: false);
    final minX = firstTop
        .map((point) => point.x)
        .reduce(math.min)
        .toDouble();
    final maxX = firstTop
        .map((point) => point.x)
        .reduce(math.max)
        .toDouble();
    final minY = firstTop
        .map((point) => point.y)
        .reduce(math.min)
        .toDouble();
    final maxY = firstTop
        .map((point) => point.y)
        .reduce(math.max)
        .toDouble();
    final start = origin + Offset(minX - 3, minY - 3);
    final end = origin + Offset(maxX + 3, maxY + 3);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 250));
    await tester.pump();
    await gesture.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(
      container.read(studioControllerProvider).selectedIds,
      {'table-iso-01', 'table-iso-02'},
    );
    expect(
      container.read(studioControllerProvider).schema.elements
          .map((element) => element.id),
      schema.elements.map((element) => element.id),
    );
  });

  testWidgets('switching between plan and isometric keeps shared selection', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'isometric-selection-preservation',
      name: 'Selection preservation',
      domainType: 'restaurant',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 20),
      elements: const [
        LayoutElement(
          id: 'stable-table-id',
          typeId: 'table_2',
          label: 'Table',
          position: Point2D(4, 3),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    controller.importJson(jsonEncode(schema.toJson()));
    controller.selectOnly('stable-table-id');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: StudioScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Isometric'));
    await tester.pumpAndSettle();
    expect(
      container.read(studioControllerProvider).selectedIds,
      {'stable-table-id'},
    );

    await tester.tap(find.text('2D'));
    await tester.pumpAndSettle();
    expect(
      container.read(studioControllerProvider).selectedIds,
      {'stable-table-id'},
    );
    final currentPosition =
        container.read(studioControllerProvider).schema.elements.single.position;
    expect(currentPosition.x, schema.elements.single.position.x);
    expect(currentPosition.y, schema.elements.single.position.y);
  });


  testWidgets('isometric marquee excludes elements on hidden levels', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'isometric-hidden-level-marquee',
      name: 'Hidden level marquee',
      domainType: 'warehouse',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 21),
      elements: const [
        LayoutElement(
          id: 'ground-rack',
          typeId: 'rack',
          label: 'Ground rack',
          position: Point2D(2, 2),
          size: Size2D(2, 1.5),
        ),
        LayoutElement(
          id: 'upper-rack-hidden',
          typeId: 'rack',
          label: 'Upper rack',
          position: Point2D(8, 5),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    const levels = [
      DigitLevelDescriptor(
        id: 'ground',
        label: 'Ground',
        planBounds: DigitRect(left: 0, top: 0, width: 12, height: 8),
        elevation: 0,
      ),
      DigitLevelDescriptor(
        id: 'upper',
        label: 'Upper',
        planBounds: DigitRect(left: 0, top: 0, width: 12, height: 8),
        elevation: 0,
      ),
    ];
    String? levelForElement(String id) => switch (id) {
          'ground-rack' => 'ground',
          'upper-rack-hidden' => 'upper',
          _ => null,
        };
    controller.importJson(jsonEncode(schema.toJson()));
    controller.setVisibleLevelIds({'ground'});

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: StudioScreen(
            levels: levels,
            levelIdForElement: levelForElement,
          ),
        ),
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
    final origin = tester.getTopLeft(painterFinder);
    final projection = DigitIsometricProjection();
    final visibleGeometry = DigitIsometricElementGeometry.fromElement(
      schema.elements.first,
      projection: projection,
    );
    final bounds = <DigitProjectedPoint>[
      ...visibleGeometry.bottom,
      ...visibleGeometry.top,
      projection.project(x: 0, y: 0),
      projection.project(x: 12, y: 0),
      projection.project(x: 12, y: 8),
      projection.project(x: 0, y: 8),
    ];
    final transform = DigitIsometricViewportTransform.fit(
      points: bounds,
      width: 240,
      height: 160,
    );
    final hiddenGeometry = DigitIsometricElementGeometry.fromElement(
      schema.elements.last,
      projection: projection,
    );
    final hiddenTop = hiddenGeometry.top
        .map(transform.projectedToViewport)
        .toList(growable: false);
    final minX = hiddenTop.map((point) => point.x).reduce(math.min).toDouble();
    final maxX = hiddenTop.map((point) => point.x).reduce(math.max).toDouble();
    final minY = hiddenTop.map((point) => point.y).reduce(math.min).toDouble();
    final maxY = hiddenTop.map((point) => point.y).reduce(math.max).toDouble();
    final start = origin + Offset(minX - 3, minY - 3);
    final end = origin + Offset(maxX + 3, maxY + 3);

    expect(tester.getRect(painterFinder).contains(start), isTrue);
    expect(tester.getRect(painterFinder).contains(end), isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 250));
    await tester.pump();
    await gesture.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(container.read(studioControllerProvider).selectedIds, isEmpty);
    expect(
      container.read(studioControllerProvider).schema.elements.length,
      2,
    );
  });


  testWidgets('cancelling an isometric marquee discards the preview', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'isometric-marquee-cancel',
      name: 'Isometric marquee cancellation',
      domainType: 'warehouse',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 21),
      elements: const [
        LayoutElement(
          id: 'selected-rack',
          typeId: 'rack',
          label: 'Selected rack',
          position: Point2D(4, 3),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    controller.importJson(jsonEncode(schema.toJson()));
    final initialCanUndo = container.read(studioControllerProvider).canUndo;
    controller.selectOnly('selected-rack');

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
    final canvasRect = tester.getRect(painterFinder);
    final start = canvasRect.topLeft + const Offset(16, 16);
    final end = canvasRect.topLeft + const Offset(96, 88);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 250));
    await tester.pump();

    expect(find.byKey(const ValueKey('digit-canvas-marquee-overlay')), findsOneWidget);
    expect(
      container.read(studioControllerProvider).selectedIds,
      {'selected-rack'},
    );

    // Pointer cancellation must discard the transient rectangle rather than
    // committing a partial selection as if the gesture ended normally.
    await gesture.cancel();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('digit-canvas-marquee-overlay')), findsNothing);
    expect(
      container.read(studioControllerProvider).selectedIds,
      {'selected-rack'},
    );
    final currentPosition =
        container.read(studioControllerProvider).schema.elements.single.position;
    expect(currentPosition.x, schema.elements.single.position.x);
    expect(currentPosition.y, schema.elements.single.position.y);
    expect(container.read(studioControllerProvider).canUndo, initialCanUndo);
  });



  testWidgets('view-mode changes cancel an active marquee gesture', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(studioControllerProvider.notifier);
    final schema = LayoutSchema(
      id: 'view-transition-marquee-cancel',
      name: 'View transition marquee cancellation',
      domainType: 'warehouse',
      canvasSize: const Size2D(12, 8),
      gridSize: 1,
      updatedAt: DateTime.utc(2026, 12, 21),
      elements: const [
        LayoutElement(
          id: 'preserved-selection',
          typeId: 'rack',
          label: 'Preserved rack',
          position: Point2D(4, 3),
          size: Size2D(2, 1.5),
        ),
      ],
    );
    controller.importJson(jsonEncode(schema.toJson()));
    final initialCanUndo = container.read(studioControllerProvider).canUndo;
    controller.selectOnly('preserved-selection');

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
    final canvasRect = tester.getRect(painterFinder);
    final start = canvasRect.topLeft + const Offset(18, 18);
    final end = canvasRect.topLeft + const Offset(100, 92);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 250));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('digit-canvas-marquee-overlay')),
      findsOneWidget,
    );

    // Switch projections while the original pointer is still down. Its
    // remaining movement must not pan or select in the new coordinate space.
    await tester.tap(find.text('2D'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('digit-canvas-marquee-overlay')),
      findsNothing,
    );
    expect(
      container.read(studioControllerProvider).selectedIds,
      {'preserved-selection'},
    );

    await gesture.moveTo(end + const Offset(30, 24));
    await tester.pump();
    await gesture.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(
      container.read(studioControllerProvider).selectedIds,
      {'preserved-selection'},
    );
    final currentPosition =
        container.read(studioControllerProvider).schema.elements.single.position;
    expect(currentPosition.x, schema.elements.single.position.x);
    expect(currentPosition.y, schema.elements.single.position.y);
    expect(container.read(studioControllerProvider).canUndo, initialCanUndo);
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

import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture() => {
  'id': 'paired-screen-restaurant',
  'name': 'Paired Restaurant',
  'domainType': 'restaurant',
  'canvasSize': {'width': 30, 'depth': 20},
  'gridSize': 0.5,
  'updatedAt': '2026-12-20T00:00:00.000Z',
  'elements': <Map<String, Object?>>[],
};

void main() {
  testWidgets('paired screen commits palette changes and saves paired JSON', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(
            initialDocumentJson: _fixture(),
          ),
        ),
      ),
    );

    expect(find.text('Paired Restaurant'), findsOneWidget);
    expect(find.byTooltip('All changes saved'), findsOneWidget);

    await tester.tap(find.text('Table (2)'));
    await tester.pump();

    expect(find.byTooltip('Unsaved changes'), findsOneWidget);
    expect(find.byKey(const ValueKey('paired-inspector-panel')), findsOneWidget);

    final labelField = find.byKey(
      const ValueKey('paired-node-label-table_2-0001'),
    );
    expect(labelField, findsOneWidget);
    await tester.enterText(labelField, 'Dining table');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Dining table'), findsWidgets);

    await tester.tap(find.text('Layers').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paired-layer-list')), findsOneWidget);
    expect(find.text('Dining table'), findsWidgets);

    await tester.tap(find.text('Inspector').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save paired document'));
    await tester.pumpAndSettle();

    expect(find.text('Layout saved'), findsOneWidget);
    expect(find.byTooltip('All changes saved'), findsOneWidget);
  });

  testWidgets('paired keyboard duplicate and undo use host history', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Layers').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('table_2-0002'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.textContaining('table_2-0002'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.textContaining('table_2-0002'), findsOneWidget);
  });

  testWidgets('paired arrow keys nudge selected nodes through host history', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    TextField numericField(String label) => tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) => widget is TextField &&
            widget.decoration?.labelText == label,
      ),
    );
    expect(numericField('X (m)').controller!.text, '2.50');
    expect(numericField('Y (m)').controller!.text, '7.00');

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(numericField('X (m)').controller!.text, '2.00');
    expect(numericField('Y (m)').controller!.text, '2.00');
  });

  testWidgets('paired screen applies the registered domain generator', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Generate layout'));
    await tester.pumpAndSettle();
    expect(find.text('Dining Floor'), findsOneWidget);
    expect(find.byKey(const ValueKey('generator-param-rows')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('generator-param-rows')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('generator-param-columns')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('generator-param-seatsPerTable')),
      '2',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('3 elements'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('apply-domain-generator')));
    await tester.pumpAndSettle();
    expect(find.text('Generated 3 elements'), findsOneWidget);
    expect(find.byTooltip('Unsaved changes'), findsOneWidget);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unsaved changes'), findsOneWidget);
  });

  testWidgets('paired screen opens saved layouts through paired JSON loader', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(
            initialDocumentJson: _fixture(),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Save paired document'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open saved layout'));
    await tester.pumpAndSettle();

    expect(find.text('Open saved layout'), findsOneWidget);
    expect(find.text('Paired Restaurant'), findsWidgets);
  });
  testWidgets('compact paired screen keeps canvas primary and opens panels as sheets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('paired-compact-workspace')), findsOneWidget);
    expect(find.byKey(const ValueKey('paired-compact-navigation')), findsOneWidget);
    expect(find.byType(DigitStudioHostEditor), findsOneWidget);
    expect(find.text('ELEMENTS'), findsNothing);

    await tester.tap(find.text('Palette'));
    await tester.pumpAndSettle();
    expect(find.text('ELEMENTS'), findsOneWidget);
    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();
    expect(find.text('ELEMENTS'), findsNothing);
    expect(find.byTooltip('Unsaved changes'), findsOneWidget);

    await tester.tap(find.text('Inspector').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paired-inspector-panel')), findsOneWidget);
    await tester.tap(find.byTooltip('Close panel'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(
      tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Redo'),
          matching: find.byType(IconButton),
        ),
      ).onPressed,
      isNotNull,
    );
  });

  testWidgets('tablet and desktop retain persistent three-pane composition', (
    tester,
  ) async {
    for (final width in [900.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('paired-wide-workspace')), findsOneWidget);
      expect(find.text('ELEMENTS'), findsOneWidget);
      expect(find.byType(DigitStudioHostEditor), findsOneWidget);
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.byKey(const ValueKey('paired-compact-navigation')), findsNothing);
      if (width < 1200) {
        expect(find.byTooltip('Hide palette'), findsOneWidget);
        expect(find.byTooltip('Hide inspector'), findsOneWidget);
        await tester.tap(find.byTooltip('Hide inspector'));
        await tester.pumpAndSettle();
        expect(find.byType(TabBar), findsNothing);
        expect(find.byType(DigitStudioHostEditor), findsOneWidget);
        await tester.tap(find.byTooltip('Show inspector'));
        await tester.pumpAndSettle();
        expect(find.byType(TabBar), findsOneWidget);
      }
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('paired inspector exposes labeled controls and accessible targets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Label'), findsWidgets);
    expect(find.bySemanticsLabel('X (m)'), findsWidgets);
    expect(find.bySemanticsLabel('Y (m)'), findsWidgets);
    expect(find.bySemanticsLabel('Width (m)'), findsWidgets);
    expect(find.bySemanticsLabel('Depth (m)'), findsWidgets);
    expect(find.bySemanticsLabel('Rotation (°)'), findsWidgets);
    expect(find.bySemanticsLabel('Locked'), findsWidgets);

    final decrease = find.byTooltip('Decrease X (m)');
    final increase = find.byTooltip('Increase X (m)');
    expect(tester.getSize(decrease).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(decrease).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(increase).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(increase).height, greaterThanOrEqualTo(48));
  });

  testWidgets('paired layer entries expose selection and reorder affordances', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layers').last);
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Reorder Table'), findsWidgets);
    expect(find.byTooltip('Reorder Table'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ListTile && widget.selected,
      ),
      findsOneWidget,
    );
  });

  testWidgets('compact navigation and panel dismissal have accessible labels', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Palette'), findsWidgets);
    expect(find.bySemanticsLabel('Inspector'), findsWidgets);
    expect(find.bySemanticsLabel('Layers'), findsWidgets);

    await tester.tap(find.text('Palette'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Close panel'), findsWidgets);
    await tester.tap(find.byTooltip('Close panel'));
    await tester.pumpAndSettle();
    expect(find.text('ELEMENTS'), findsNothing);
  });

  testWidgets('paired Alt+Arrow resizes through one host history entry', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );
    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();

    TextField numericField(String label) => tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) => widget is TextField &&
            widget.decoration?.labelText == label,
      ),
    );
    double fieldValue(String label) =>
        double.parse(numericField(label).controller!.text);

    final initialWidth = fieldValue('Width (m)');
    final initialDepth = fieldValue('Depth (m)');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    expect(fieldValue('Width (m)'), initialWidth + 0.5);
    expect(fieldValue('Depth (m)'), initialDepth);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(fieldValue('Width (m)'), initialWidth);
  });

  testWidgets('paired Q/E rotates through one host history entry', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DigitStudioPairedScreen(initialDocumentJson: _fixture()),
        ),
      ),
    );
    await tester.tap(find.text('Table (2)'));
    await tester.pumpAndSettle();

    TextField rotationField() => tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) => widget is TextField &&
            widget.decoration?.labelText == 'Rotation (°)',
      ),
    );
    double rotation() => double.parse(rotationField().controller!.text);

    expect(rotation(), 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(rotation(), 5);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(rotation(), 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    await tester.pumpAndSettle();
    expect(rotation(), 355);
  });

}

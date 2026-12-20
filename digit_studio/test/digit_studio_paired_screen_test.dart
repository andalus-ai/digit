import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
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

    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paired-layer-list')), findsOneWidget);
    expect(find.text('Dining table'), findsWidgets);

    await tester.tap(find.text('Inspector'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save paired document'));
    await tester.pumpAndSettle();

    expect(find.text('Layout saved'), findsOneWidget);
    expect(find.byTooltip('All changes saved'), findsOneWidget);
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
}

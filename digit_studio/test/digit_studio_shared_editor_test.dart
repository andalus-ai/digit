import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture() => {
  'id': 'restaurant-a',
  'name': 'Restaurant A',
  'domainType': 'restaurant',
  'canvasSize': {'width': 30, 'depth': 20},
  'gridSize': 0.5,
  'updatedAt': '2026-12-19T00:00:00.000Z',
  'elements': [
    {
      'id': 'table-01',
      'typeId': 'table_2',
      'label': 'T-01',
      'position': {'x': 10, 'y': 10},
      'size': {'width': 100, 'depth': 60},
      'status': 'available',
    },
  ],
};

Future<void> _tapCanvasAt(WidgetTester tester, Offset position) =>
    tester.tapAt(
      tester.getTopLeft(find.byKey(const ValueKey('shared-editor-host'))) +
          position,
    );

void main() {
  testWidgets('commits one shared-editor operation to the paired Studio session', (
    tester,
  ) async {
    final session = DigitStudioEditorSession.openJson(_fixture());
    var sessionChangeCount = 0;
    var selectedNodeIds = <String>[];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          key: const ValueKey('shared-editor-host'),
          width: 400,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) => DigitStudioSharedEditor(
              session: session,
              preset: DomainPresets.restaurant,
              selectedNodeIds: selectedNodeIds,
              onSelectionChanged: (ids) {
                setState(() => selectedNodeIds = ids);
              },
              onSessionChanged: (_) {
                sessionChangeCount++;
                setState(() {});
              },
              createEditorId: (prefix) => '${prefix}_test_${sessionChangeCount}',
            ),
          ),
        ),
      ),
    ));

    await _tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.tap(find.byTooltip('Duplicate object'));
    await tester.pump();

    expect(sessionChangeCount, 1);
    expect(session.document.nodes, hasLength(2));
    expect(session.canUndo, isTrue);
    expect(session.toStudioJson()['elements'], hasLength(2));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(sessionChangeCount, 2);
    expect(session.document.nodes, hasLength(1));
    expect(session.canRedo, isTrue);

    await tester.tap(find.byTooltip('Redo'));
    await tester.pump();
    expect(sessionChangeCount, 3);
    expect(session.document.nodes, hasLength(2));
    expect(session.toStudioJson()['elements'], hasLength(2));
  });

  testWidgets('keeps selection controlled by the embedding host', (
    tester,
  ) async {
    final session = DigitStudioEditorSession.openJson(_fixture());
    var selectedNodeIds = <String>[];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          key: const ValueKey('shared-editor-host'),
          width: 400,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) => DigitStudioSharedEditor(
              session: session,
              preset: DomainPresets.restaurant,
              selectedNodeIds: selectedNodeIds,
              onSelectionChanged: (ids) {
                setState(() => selectedNodeIds = ids);
              },
              onSessionChanged: (_) {},
            ),
          ),
        ),
      ),
    ));

    await _tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();

    expect(selectedNodeIds, ['table-01']);
    expect(session.document.nodes, hasLength(1));
    expect(session.canUndo, isFalse);
  });
}

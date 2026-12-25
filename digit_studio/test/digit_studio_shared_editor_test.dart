import 'package:alhambra_digit_editor/digit_editor.dart';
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

Finder _canvasSurface() => find.byWidgetPredicate(
      (widget) =>
          widget is GestureDetector &&
          widget.onScaleStart != null &&
          widget.onScaleUpdate != null &&
          widget.onScaleEnd != null,
    );

Future<void> _tapCanvasAt(WidgetTester tester, Offset position) =>
    tester.tapAt(tester.getTopLeft(_canvasSurface()) + position);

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

    session.undo();
    expect(sessionChangeCount, 1);
    expect(session.document.nodes, hasLength(1));
    expect(session.canRedo, isTrue);

    session.redo();
    expect(sessionChangeCount, 1);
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

  testWidgets('host editor routes document and history through one controller', (
    tester,
  ) async {
    final host = DigitStudioHostController.openJson(_fixture());
    addTearDown(host.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: DigitStudioHostEditor(
              host: host,
              preset: DomainPresets.restaurant,
              createEditorId: (prefix) => '${prefix}_host_test',
            ),
          ),
        ),
      ),
    );

    await _tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    expect(host.state.selectedNodeIds, {'table-01'});
    expect(host.state.canUndo, isFalse);

    await tester.tap(find.byTooltip('Duplicate object'));
    await tester.pump();

    expect(host.document.nodes, hasLength(2));
    expect(host.state.canUndo, isTrue);
    expect(host.snapshot.toStudioJson()['elements'], hasLength(2));

    host.undo();
    await tester.pump();
    expect(host.document.nodes, hasLength(1));
    expect(host.state.canRedo, isTrue);

    host.redo();
    await tester.pump();
    expect(host.document.nodes, hasLength(2));
    expect(host.snapshot.toStudioJson()['elements'], hasLength(2));
  });

  testWidgets('host editor selection is transient and host-owned', (
    tester,
  ) async {
    final host = DigitStudioHostController.openJson(_fixture());
    addTearDown(host.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: DigitStudioHostEditor(
              host: host,
              preset: DomainPresets.restaurant,
            ),
          ),
        ),
      ),
    );

    await _tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();

    expect(host.state.selectedNodeIds, {'table-01'});
    expect(host.document.revision, 0);
    expect(host.state.canUndo, isFalse);
  });


  testWidgets('host snap preference is passed independently from grid visibility', (
    tester,
  ) async {
    final host = DigitStudioHostController.openJson(_fixture());
    addTearDown(host.dispose);
    host.setSnapToGrid(false);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: DigitStudioHostEditor(
              host: host,
              preset: DomainPresets.restaurant,
              showGrid: true,
              gridSize: 10,
            ),
          ),
        ),
      ),
    );

    final canvas = tester.widget<LayoutEditorCanvas>(
      find.byType(LayoutEditorCanvas),
    );
    expect(canvas.snapToGrid, isFalse);
    expect(canvas.showGrid, isTrue);
    expect(canvas.gridSize, 10);

    final gesture = await tester.startGesture(
      tester.getTopLeft(_canvasSurface()) + const Offset(50, 40),
    );
    await gesture.moveBy(const Offset(17, 7));
    await tester.pump();
    // The first movement crosses touch slop and establishes the scale gesture.
    await gesture.moveBy(const Offset(20, 10));
    await tester.pump();
    // A second movement is then delivered as a real gesture update.
    await gesture.moveBy(const Offset(30, 20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(host.document.nodeById('table-01')!.geometry.left, closeTo(60, 0.001));
    expect(host.document.nodeById('table-01')!.geometry.top, closeTo(40, 0.001));
    expect(host.document.revision, 1);
    expect(host.state.canUndo, isTrue);
  });

}

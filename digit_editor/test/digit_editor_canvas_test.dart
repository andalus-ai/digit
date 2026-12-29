import 'dart:ui' as ui;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutDocument floorPlan({bool twoNodes = false}) => LayoutDocument(
      id: 'floor-plan',
      nodes: [
        LayoutNode(
          id: 'table-1',
          kind: 'restaurant.table',
          geometry: const LayoutRect(
            left: 10, top: 10, width: 100, height: 60,
          ),
        ),
        if (twoNodes)
          LayoutNode(
            id: 'table-2',
            kind: 'restaurant.table',
            geometry: const LayoutRect(
              left: 150, top: 10, width: 100, height: 60,
            ),
          ),
      ],
    );

Future<void> tapCanvasAt(WidgetTester tester, Offset position) =>
    tester.tapAt(tester.getTopLeft(find.byType(CustomPaint)) + position);

Widget editorHost({
  required LayoutDocument document,
  required ValueChanged<LayoutDocument> onChanged,
  ValueChanged<List<String>>? onSelectionChanged,
  List<String> selectedNodeIds = const [],
  ValueChanged<LayoutRotationChange>? onRotationCommitted,
  LayoutComponentRegistry? registry,
}) =>
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: LayoutEditorCanvas(
            document: document,
            onDocumentChanged: onChanged,
            onSelectionChanged: onSelectionChanged,
            selectedNodeIds: selectedNodeIds,
            onRotationCommitted: onRotationCommitted,
            registry: registry,
          ),
        ),
      ),
    );

void main() {
  testWidgets('renders nodes and reports tap selection', (tester) async {
    List<String>? selected;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      onChanged: (_) {},
      onSelectionChanged: (ids) => selected = ids,
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();

    expect(selected, ['table-1']);
    expect(find.byType(CustomPaint), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Layout editor canvas')), findsOneWidget);
  });


  testWidgets('can disable grid snapping while keeping the grid visible', (
    tester,
  ) async {
    var changed = floorPlan();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: LayoutEditorCanvas(
              document: changed,
              onDocumentChanged: (next) => changed = next,
              gridSize: 10,
              snapToGrid: false,
              showGrid: true,
              enableAlignmentSnapping: false,
            ),
          ),
        ),
      ),
    );

    await tester.dragFrom(
      tester.getTopLeft(find.byType(CustomPaint)) + const Offset(50, 40),
      const Offset(17, 7),
    );
    await tester.pumpAndSettle();

    expect(changed.nodeById('table-1')!.geometry.left, 27);
    expect(changed.nodeById('table-1')!.geometry.top, 17);
  });

  testWidgets('routes captured extension gestures through shared canvas', (tester) async {
    final updates = <LayoutPoint>[];
    var started = false;
    var finished = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: LayoutEditorCanvas(
            document: floorPlan(),
            onDocumentChanged: (_) {},
            onCustomGestureStart: (document, selected, point) {
              started = selected == ['table-1'] && point == const LayoutPoint(50, 40);
              return started;
            },
            onCustomGestureUpdate: updates.add,
            onCustomGestureEnd: () => finished = true,
          ),
        ),
      ),
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.dragFrom(
      tester.getTopLeft(find.byType(CustomPaint)) + const Offset(50, 40),
      const Offset(20, 10),
    );
    await tester.pumpAndSettle();

    expect(started, isTrue);
    expect(updates, isNotEmpty);
    expect(updates.last, const LayoutPoint(70, 50));
    expect(finished, isTrue);
  });

  testWidgets('hit testing follows rotated node geometry', (tester) async {
    final document = LayoutDocument(id: 'rotated-hit-test', nodes: [
      LayoutNode(
        id: 'rotated',
        kind: 'restaurant.table',
        geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 50),
        transform: const LayoutTransform(rotationDegrees: 90),
      ),
    ]);
    List<String>? selected;
    await tester.pumpWidget(editorHost(
      document: document,
      onChanged: (_) {},
      onSelectionChanged: (ids) => selected = ids,
    ));

    // This point is inside the unrotated rectangle but outside the rotated one.
    await tapCanvasAt(tester, const Offset(1, 1));
    await tester.pump();
    expect(selected, isEmpty);

    // This point lies inside the rotated rectangle.
    await tapCanvasAt(tester, const Offset(50, 0));
    await tester.pump();
    expect(selected, ['rotated']);
  });

  testWidgets('commits a completed node drag as one document update',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      onChanged: (next) => committed = next,
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.dragFrom(tester.getTopLeft(find.byType(CustomPaint)) + const Offset(50, 40), const Offset(20, 15));
    await tester.pumpAndSettle();

    expect(committed, isNotNull);
    expect(committed!.nodeById('table-1')!.geometry.position,
        const LayoutPoint(30, 25));
    expect(committed!.revision, 1);
  });

  testWidgets('Shift+tap selects multiple nodes and group drag commits once',
      (tester) async {
    LayoutDocument? committed;
    List<String>? selected;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
      onSelectionChanged: (ids) => selected = ids,
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(190, 40));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    expect(selected, ['table-1', 'table-2']);

    await tester.dragFrom(tester.getTopLeft(find.byType(CustomPaint)) + const Offset(190, 40), const Offset(20, 15));
    await tester.pumpAndSettle();

    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-1')!.geometry.position,
        const LayoutPoint(30, 25));
    expect(committed!.nodeById('table-2')!.geometry.position,
        const LayoutPoint(170, 25));
  });

  testWidgets('snaps a dragged node to a nearby sibling edge',
      (tester) async {
    final document = LayoutDocument(
      id: 'alignment-floor',
      nodes: [
        LayoutNode(
          id: 'moving',
          kind: 'restaurant.table',
          geometry: const LayoutRect(
            left: 10, top: 10, width: 100, height: 60,
          ),
        ),
        LayoutNode(
          id: 'target',
          kind: 'restaurant.table',
          geometry: const LayoutRect(
            left: 150, top: 10, width: 100, height: 60,
          ),
        ),
      ],
    );
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: document,
      onChanged: (next) => committed = next,
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.dragFrom(tester.getTopLeft(find.byType(CustomPaint)) + const Offset(50, 40), const Offset(35, 0));
    await tester.pumpAndSettle();

    expect(committed, isNotNull);
    expect(committed!.nodeById('moving')!.geometry.left, 50);
    expect(committed!.revision, 1);
  });

  test('renderer registry rejects duplicate component kinds', () {
    void painter(
      ui.Canvas canvas,
      ui.Rect bounds,
      LayoutNode node,
      bool selected,
      double scale,
    ) {}

    expect(
      () => LayoutComponentRegistry([
        LayoutComponentRenderer(kind: 'restaurant.table', paint: painter),
        LayoutComponentRenderer(kind: 'restaurant.table', paint: painter),
      ]),
      throwsArgumentError,
    );
  });

  testWidgets('uses the registered extension renderer for its node kind',
      (tester) async {
    var rendererCalled = false;
    final registry = LayoutComponentRegistry([
      LayoutComponentRenderer(
        kind: 'restaurant.table',
        paint: (canvas, bounds, node, selected, scale) {
          rendererCalled = true;
          canvas.drawOval(
            bounds,
            ui.Paint()..color = const ui.Color(0xFF00AA00),
          );
        },
      ),
    ]);

    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      onChanged: (_) {},
      registry: registry,
    ));

    expect(rendererCalled, isTrue);
  });

  testWidgets('resizes a selected node from its corner in one commit',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      onChanged: (next) => committed = next,
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.dragFrom(tester.getTopLeft(find.byType(CustomPaint)) + const Offset(10, 10), const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-1')!.geometry,
        const LayoutRect(left: 20, top: 20, width: 90, height: 50));
  });

  testWidgets('keeps undo history when host echoes emitted document snapshots',
      (tester) async {
    var current = floorPlan();
    late StateSetter hostSetState;
    LayoutDocument? committed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) {
              hostSetState = setState;
              return LayoutEditorCanvas(
                document: current,
                onDocumentChanged: (next) {
                  committed = next;
                  hostSetState(() => current = next);
                },
              );
            },
          ),
        ),
      ),
    ));

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.tap(find.byTooltip('Duplicate object'));
    await tester.pump();
    expect(current.nodes, hasLength(2));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(committed!.nodes, hasLength(1));
    expect(committed!.revision, 2);
    expect(find.byTooltip('Redo'), findsOneWidget);
  });

  testWidgets('host-managed mode delegates history without a canvas history stack', (tester) async {
    var current = floorPlan();
    final history = LayoutDocumentHistory(current);
    var commitCount = 0;
    late StateSetter hostSetState;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) {
              hostSetState = setState;
              return LayoutEditorCanvas(
                document: current,
                onDocumentChanged: (next) {
                  commitCount++;
                  history.commit(next);
                  hostSetState(() => current = history.current);
                },
                historyMode: LayoutEditorHistoryMode.hostManaged,
                canUndo: history.canUndo,
                canRedo: history.canRedo,
                onUndoRequested: () {
                  hostSetState(() => current = history.undo());
                },
                onRedoRequested: () {
                  hostSetState(() => current = history.redo());
                },
              );
            },
          ),
        ),
      ),
    ));

    expect(tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Undo'),
        matching: find.byType(IconButton),
      ),
    ).onPressed, isNull);

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.tap(find.byTooltip('Duplicate object'));
    await tester.pump();

    expect(commitCount, 1);
    expect(current.nodes, hasLength(2));
    expect(tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Undo'),
        matching: find.byType(IconButton),
      ),
    ).onPressed, isNotNull);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(commitCount, 1);
    expect(current.nodes, hasLength(1));

    await tester.tap(find.byTooltip('Redo'));
    await tester.pump();
    expect(commitCount, 1);
    expect(current.nodes, hasLength(2));
  });

  testWidgets('duplicates selected object and supports undo and redo', (tester) async {
    LayoutDocument? committed;
    final document = LayoutDocument(
      id: 'named-floor',
      nodes: [
        LayoutNode(
          id: 'table-1',
          kind: 'restaurant.table',
          name: 'Window table',
          domainEntityId: 'domain-table-1',
          geometry: const LayoutRect(left: 10, top: 10, width: 100, height: 60),
        ),
      ],
    );
    await tester.pumpWidget(editorHost(
      document: document,
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.tap(find.byTooltip('Duplicate object'));
    await tester.pump();

    expect(committed!.revision, 1);
    expect(committed!.nodes, hasLength(2));
    final copy = committed!.nodes.last;
    expect(copy.name, 'Window table');
    expect(copy.domainEntityId, isNull);
    expect(copy.geometry.left, 26);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(committed!.revision, 2);
    expect(committed!.nodes, hasLength(1));

    await tester.tap(find.byTooltip('Redo'));
    await tester.pump();
    expect(committed!.revision, 3);
    expect(committed!.nodes, hasLength(2));
  });

  testWidgets('groups and ungroups selected objects in single operations',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(190, 40));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    await tester.tap(find.byTooltip('Group objects'));
    await tester.pump();
    final groupId = committed!.nodeById('table-1')!.groupId;
    expect(groupId, isNotNull);
    expect(committed!.nodeById('table-2')!.groupId, groupId);
    expect(committed!.revision, 1);

    await tester.tap(find.byTooltip('Ungroup objects'));
    await tester.pump();
    expect(committed!.nodeById('table-1')!.groupId, isNull);
    expect(committed!.nodeById('table-2')!.groupId, isNull);
    expect(committed!.revision, 2);
  });

  testWidgets('renames and deletes selected object', (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.tap(find.byTooltip('Rename object'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Entrance table');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(committed!.nodeById('table-1')!.name, 'Entrance table');
    expect(committed!.revision, 1);
    await tester.tap(find.byTooltip('Delete object'));
    await tester.pump();
    expect(committed!.nodes, isEmpty);
    expect(committed!.revision, 2);
  });

  testWidgets('layer panel toggles visibility and locking as document edits',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));

    expect(find.text('Layers'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide layer').first);
    await tester.pump();
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-1')!.isVisible, isFalse);

    await tester.tap(find.byTooltip('Lock layer').first);
    await tester.pump();
    expect(committed!.revision, 2);
    expect(committed!.nodeById('table-1')!.isLocked, isTrue);
  });

  testWidgets('layer panel reorder commits one ordered document revision',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));
    final first = find.byKey(const ValueKey('table-1'));
    final second = find.byKey(const ValueKey('table-2'));
    final gesture = await tester.startGesture(tester.getCenter(first));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(second));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodes.map((node) => node.id), ['table-2', 'table-1']);
  });

  testWidgets('arrange toolbar aligns a multi-selection in one update',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(190, 40));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    expect(find.text('Align left'), findsOneWidget);
    await tester.tap(find.text('Align left'));
    await tester.pump();
    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-1')!.geometry.left, 10);
    expect(committed!.nodeById('table-2')!.geometry.left, 10);
  });

  testWidgets('multi-selection corner handle resizes the group once',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(190, 40));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    final canvasOrigin = tester.getTopLeft(find.byType(CustomPaint));
    await tester.dragFrom(
      canvasOrigin + const Offset(250, 70),
      const Offset(20, 20),
    );
    await tester.pumpAndSettle();
    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-1')!.geometry.width, greaterThan(100));
    expect(committed!.nodeById('table-2')!.geometry.width, greaterThan(100));
    expect(committed!.nodeById('table-2')!.geometry.right, closeTo(270, 0.01));
  });

  testWidgets('Ctrl+Shift+L keyboard shortcut aligns selected nodes',
      (tester) async {
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (next) => committed = next,
    ));
    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(190, 40));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('table-2')!.geometry.left, 10);
  });

  testWidgets('distribute toolbar command spaces three selected nodes',
      (tester) async {
    final document = LayoutDocument(
      id: 'distribution-floor',
      nodes: [
        LayoutNode(
          id: 'one',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 10, top: 10, width: 40, height: 30),
        ),
        LayoutNode(
          id: 'two',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 100, top: 10, width: 40, height: 30),
        ),
        LayoutNode(
          id: 'three',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 250, top: 10, width: 40, height: 30),
        ),
      ],
    );
    LayoutDocument? committed;
    await tester.pumpWidget(editorHost(
      document: document,
      onChanged: (next) => committed = next,
    ));

    await tapCanvasAt(tester, const Offset(25, 25));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tapCanvasAt(tester, const Offset(115, 25));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    final canvasOrigin = tester.getTopLeft(find.byType(CustomPaint));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tapAt(canvasOrigin + const Offset(270, 25));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    expect(find.text('Distribute H'), findsOneWidget);
    await tester.tap(find.text('Distribute H'));
    await tester.pump();

    expect(committed, isNotNull);
    expect(committed!.revision, 1);
    expect(committed!.nodeById('one')!.geometry.left, 10);
    expect(committed!.nodeById('two')!.geometry.left, 130);
    expect(committed!.nodeById('three')!.geometry.left, 250);
  });

  testWidgets('exposes visible canvas nodes as selectable semantic targets',
      (tester) async {
    List<String>? selected;
    await tester.pumpWidget(editorHost(
      document: floorPlan(twoNodes: true),
      onChanged: (_) {},
      onSelectionChanged: (ids) => selected = ids,
    ));

    final first = find.bySemanticsLabel('restaurant.table, table-1');
    final second = find.bySemanticsLabel('restaurant.table, table-2');
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    expect(
      tester.getSemantics(first).getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
    expect(
      tester.getSemantics(first).getSemanticsData().hasFlag(SemanticsFlag.isSelected),
      isFalse,
    );

    await tapCanvasAt(tester, const Offset(50, 40));
    await tester.pump();
    expect(selected, ['table-1']);
    expect(
      tester.getSemantics(first).getSemanticsData().hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
  });

  testWidgets('locked canvas nodes are announced but not selectable',
      (tester) async {
    final document = LayoutDocument(
      id: 'locked-canvas',
      nodes: [
        LayoutNode(
          id: 'locked-table',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 10, top: 10, width: 100, height: 60),
          isLocked: true,
        ),
      ],
    );
    await tester.pumpWidget(editorHost(
      document: document,
      onChanged: (_) {},
    ));

    final locked = find.bySemanticsLabel('restaurant.table, locked-table');
    expect(locked, findsOneWidget);
    final data = tester.getSemantics(locked).getSemanticsData();
    expect(data.value, 'Locked');
    expect(data.hasAction(SemanticsAction.tap), isFalse);
  });


  testWidgets('semantic bounds follow rotated nodes and viewport transforms',
      (tester) async {
    final document = LayoutDocument(
      id: 'rotated-semantic-canvas',
      nodes: [
        LayoutNode(
          id: 'rotated-table',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 10, top: 10, width: 100, height: 60),
          transform: const LayoutTransform(rotationDegrees: 90),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: LayoutEditorCanvas(
            document: document,
            onDocumentChanged: (_) {},
            initialScale: 2,
            initialTranslation: const Offset(10, 20),
          ),
        ),
      ),
    ));

    final target = find.bySemanticsLabel('restaurant.table, rotated-table');
    expect(target, findsOneWidget);
    final bounds = tester.getRect(target);
    expect(bounds.width, greaterThan(100));
    expect(bounds.height, greaterThan(100));
    expect(bounds.left, greaterThan(10));
  });


  testWidgets('arrow keys move selected nodes in one document commit',
      (tester) async {
    LayoutDocument? changed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      selectedNodeIds: const ['table-1'],
      onChanged: (value) => changed = value,
    ));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();

    expect(changed, isNotNull);
    expect(changed!.nodeById('table-1')!.geometry.left, 20);
    expect(changed!.revision, 1);
  });

  testWidgets('Alt plus arrow resizes selection without crossing minimum size',
      (tester) async {
    LayoutDocument? changed;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      selectedNodeIds: const ['table-1'],
      onChanged: (value) => changed = value,
    ));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();

    expect(changed!.nodeById('table-1')!.geometry.width, 101);
    expect(changed!.revision, 1);
  });

  testWidgets('Q and E request one keyboard rotation transaction',
      (tester) async {
    LayoutRotationChange? rotation;
    await tester.pumpWidget(editorHost(
      document: floorPlan(),
      selectedNodeIds: const ['table-1'],
      onChanged: (_) {},
      onRotationCommitted: (value) => rotation = value,
    ));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyE);

    expect(rotation, isNotNull);
    expect(rotation!.nodeIds, ['table-1']);
    expect(rotation!.endDegrees, 5);
    expect(rotation!.isPreview, isFalse);
  });


}

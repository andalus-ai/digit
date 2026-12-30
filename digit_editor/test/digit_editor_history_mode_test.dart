import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutDocument _document() => LayoutDocument(
  id: 'controlled-floor',
  nodes: [
    LayoutNode(
      id: 'table-1',
      kind: 'restaurant.table',
      geometry: const LayoutRect(
        left: 10,
        top: 10,
        width: 100,
        height: 60,
      ),
    ),
  ],
);

Future<void> _tapCanvasAt(WidgetTester tester, Offset position) =>
    tester.tapAt(tester.getTopLeft(find.byType(CustomPaint)) + position);

void main() {
  testWidgets(
    'host-controlled mode emits one completed move and has no private undo UI',
    (tester) async {
      final commits = <LayoutDocument>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: LayoutEditorCanvas(
                document: _document(),
                historyMode: DigitEditorHistoryMode.hostControlled,
                onDocumentChanged: commits.add,
              ),
            ),
          ),
        ),
      );

      await _tapCanvasAt(tester, const Offset(50, 40));
      await tester.pump();
      await tester.dragFrom(
        tester.getTopLeft(find.byType(CustomPaint)) + const Offset(50, 40),
        const Offset(20, 15),
      );
      await tester.pumpAndSettle();

      expect(commits, hasLength(1));
      expect(commits.single.revision, 1);
      expect(
        commits.single.nodeById('table-1')!.geometry.position,
        const LayoutPoint(30, 25),
      );
      expect(find.byTooltip('Undo'), findsNothing);
      expect(find.byTooltip('Redo'), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      // The canvas does not consume host undo shortcuts or emit a second
      // document change. The host may route that shortcut to its own session.
      expect(commits, hasLength(1));
    },
  );

  testWidgets('canvas node targets participate in keyboard focus traversal', (
    tester,
  ) async {
    final selections = <List<String>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: LayoutEditorCanvas(
              document: _document(),
              historyMode: DigitEditorHistoryMode.hostControlled,
              onDocumentChanged: (_) {},
              onSelectionChanged: (ids) => selections.add(ids),
            ),
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics &&
            widget.label == 'restaurant.table, table-1' &&
            widget.focusable,
      ),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(selections, isNotEmpty);
    expect(selections.last, ['table-1']);
  });

  testWidgets('self-managed mode remains the default compatibility behavior', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: LayoutEditorCanvas(
              document: _document(),
              onDocumentChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.byTooltip('Redo'), findsOneWidget);
  });
}

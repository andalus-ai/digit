import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rotation change captures stable selection and shortest delta', () {
    final change = LayoutRotationChange(
      nodeIds: ['a', 'b'],
      baseRevision: 4,
      startDegrees: 350,
      endDegrees: 10,
      isPreview: false,
    );
    expect(change.nodeIds, ['a', 'b']);
    expect(change.baseRevision, 4);
    expect(change.deltaDegrees, 20);
    expect(change.isNoOp, isFalse);
  });

  test('rotation change rejects empty or duplicate selection', () {
    expect(
      () => LayoutRotationChange(
        nodeIds: const [],
        baseRevision: 0,
        startDegrees: 0,
        endDegrees: 10,
        isPreview: true,
      ),
      throwsArgumentError,
    );
    expect(
      () => LayoutRotationChange(
        nodeIds: ['a', 'a'],
        baseRevision: 0,
        startDegrees: 0,
        endDegrees: 10,
        isPreview: true,
      ),
      throwsArgumentError,
    );
  });

  testWidgets('canvas exposes rotation handle and emits preview then one commit',
      (tester) async {
    final document = LayoutDocument(
      id: 'rotation-floor',
      nodes: [
        LayoutNode(
          id: 'table-a',
          kind: 'restaurant.table',
          geometry: const LayoutRect(
            left: 10, top: 10, width: 100, height: 60,
          ),
        ),
      ],
    );
    final previews = <LayoutRotationChange>[];
    final commits = <LayoutRotationChange>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: LayoutEditorCanvas(
            document: document,
            onDocumentChanged: (_) {},
            rotationSnapSettings: const LayoutRotationSnapSettings(
              enabled: false,
            ),
            onRotationPreviewChanged: previews.add,
            onRotationCommitted: commits.add,
          ),
        ),
      ),
    ));

    final canvas = find.byType(CustomPaint).first;
    final origin = tester.getTopLeft(canvas);
    await tester.tapAt(origin + const Offset(50, 40));
    await tester.pump();

    // The handle is rendered to the right of the selected bounds.
    final gesture = await tester.startGesture(origin + const Offset(138, 40));
    await gesture.moveTo(origin + const Offset(115, 95));
    await tester.pump();
    expect(previews, isNotEmpty);
    expect(commits, isEmpty);
    await gesture.up();
    await tester.pump();

    expect(commits, hasLength(1));
    expect(commits.single.nodeIds, ['table-a']);
    expect(commits.single.baseRevision, 0);
    expect(commits.single.deltaDegrees, closeTo(45, 0.01));
    expect(commits.single.isPreview, isFalse);
  });

  testWidgets('canvas exposes accessible one-degree rotation actions',
      (tester) async {
    final document = LayoutDocument(
      id: 'rotation-accessibility',
      nodes: [
        LayoutNode(
          id: 'table-a',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 10, top: 10, width: 100, height: 60),
        ),
      ],
    );
    final commits = <LayoutRotationChange>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutEditorCanvas(
          document: document,
          onDocumentChanged: (_) {},
          rotationDegrees: 15,
          onRotationCommitted: commits.add,
        ),
      ),
    ));
    await tester.tapAt(tester.getTopLeft(find.byType(CustomPaint).first) +
        const Offset(50, 40));
    await tester.pump();
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    expect(find.bySemanticsLabel('Rotate selection'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Rotate selection'));
    tester.binding.pipelineOwner.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.increase,
    );
    await tester.pump();
    expect(commits, hasLength(1));
    expect(commits.single.endDegrees, 16);
    expect(commits.single.isPreview, isFalse);
  });

  testWidgets('canvas does not show rotation handle without host commit callback',
      (tester) async {
    final document = LayoutDocument(
      id: 'rotation-floor',
      nodes: [
        LayoutNode(
          id: 'table-a',
          kind: 'restaurant.table',
          geometry: const LayoutRect(left: 10, top: 10, width: 100, height: 60),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutEditorCanvas(
          document: document,
          onDocumentChanged: (_) {},
        ),
      ),
    ));
    final canvas = find.byType(CustomPaint).first;
    final origin = tester.getTopLeft(canvas);
    await tester.tapAt(origin + const Offset(50, 40));
    await tester.pump();
    // Without a commit boundary, the shared editor must not offer an inert tool.
    expect(find.text('↻'), findsNothing);
  });
}

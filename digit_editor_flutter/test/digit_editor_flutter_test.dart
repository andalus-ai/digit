import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_flutter/digit_editor_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LayoutComponentRegistry', () {
    test('rejects duplicate kinds deterministically', () {
      Widget builder(BuildContext context, LayoutNode node, bool selected) =>
          const SizedBox();

      expect(
        () => LayoutComponentRegistry([
          LayoutComponentDefinition(kind: 'restaurant.table', builder: builder),
          LayoutComponentDefinition(kind: 'restaurant.table', builder: builder),
        ]),
        throwsArgumentError,
      );
    });
  });

  testWidgets('renders extension nodes and an unknown-kind fallback',
      (tester) async {
    final document = LayoutDocument(
      id: 'area-1',
      nodes: [
        LayoutNode(
          id: 'table-node-1',
          kind: 'restaurant.table',
          domainEntityId: 'table-1',
          geometry: LayoutRect(left: 20, top: 30, width: 100, height: 80),
        ),
        LayoutNode(
          id: 'unknown-node-1',
          kind: 'future.component',
          geometry: LayoutRect(left: 160, top: 30, width: 100, height: 80),
        ),
      ],
    );
    final registry = LayoutComponentRegistry([
      LayoutComponentDefinition(
        kind: 'restaurant.table',
        builder: (context, node, selected) => const Center(
          child: Text('Restaurant table'),
        ),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayoutEditorCanvas(
            document: document,
            registry: registry,
            canvasWidth: 400,
            canvasHeight: 300,
            onDocumentChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Restaurant table'), findsOneWidget);
    expect(find.text('future.component'), findsOneWidget);
  });
}

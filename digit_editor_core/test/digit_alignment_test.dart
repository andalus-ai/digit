import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_core/digit_editor_core.dart';
import 'package:test/test.dart';

void main() {
  final document = LayoutDocument(
    id: 'alignment',
    nodes: [
      LayoutNode(
        id: 'moving',
        kind: 'generic.box',
        geometry: const LayoutRect(
          left: 10, top: 10, width: 40, height: 30,
        ),
      ),
      LayoutNode(
        id: 'target',
        kind: 'generic.box',
        geometry: const LayoutRect(
          left: 100, top: 80, width: 50, height: 40,
        ),
      ),
    ],
  );

  const snapper = LayoutAlignmentSnapper();

  test('snaps moving right edge to target left edge and returns a guide', () {
    final result = snapper.snapMove(
      document: document,
      selection: EditorSelection(['moving']),
      proposedDelta: const LayoutPoint(48, 0),
      threshold: 8,
    );

    expect(result.delta, const LayoutPoint(50, 0));
    expect(result.guides, hasLength(1));
    expect(result.guides.single.axis, LayoutAlignmentAxis.vertical);
    expect(result.guides.single.position, 100);
  });

  test('snaps horizontal center features independently', () {
    final result = snapper.snapMove(
      document: document,
      selection: EditorSelection(['moving']),
      proposedDelta: const LayoutPoint(0, 54),
      threshold: 8,
    );

    expect(result.delta.y, 55);
    expect(result.guides, hasLength(1));
    expect(result.guides.single.axis, LayoutAlignmentAxis.horizontal);
    expect(result.guides.single.position, 100);
  });

  test('does not snap beyond threshold or to another selected node', () {
    final far = snapper.snapMove(
      document: document,
      selection: EditorSelection(['moving']),
      proposedDelta: const LayoutPoint(0, 0),
      threshold: 2,
    );
    expect(far.delta, const LayoutPoint(0, 0));
    expect(far.guides, isEmpty);

    final allSelected = snapper.snapMove(
      document: document,
      selection: EditorSelection(['moving', 'target']),
      proposedDelta: const LayoutPoint(0, 0),
      threshold: 100,
    );
    expect(allSelected.delta, const LayoutPoint(0, 0));
    expect(allSelected.guides, isEmpty);
  });

  test('rejects invalid thresholds', () {
    expect(
      () => snapper.snapMove(
        document: document,
        selection: EditorSelection(['moving']),
        proposedDelta: const LayoutPoint(0, 0),
        threshold: -1,
      ),
      throwsArgumentError,
    );
  });
}

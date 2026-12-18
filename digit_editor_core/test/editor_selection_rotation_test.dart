import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_core/digit_editor_core.dart';
import 'package:test/test.dart';

void main() {
  test('selection bounds include each node rotated visual extent', () {
    final document = LayoutDocument(id: 'selection', nodes: [
      LayoutNode(
        id: 'rotated',
        kind: 'shape.rect',
        geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 50),
        transform: const LayoutTransform(rotationDegrees: 90),
      ),
      LayoutNode(
        id: 'plain',
        kind: 'shape.rect',
        geometry: const LayoutRect(left: 200, top: 0, width: 50, height: 50),
      ),
    ]);

    final bounds = EditorSelection(['rotated', 'plain']).boundsIn(document)!;
    expect(bounds.left, closeTo(25, 0.0001));
    expect(bounds.top, closeTo(-25, 0.0001));
    expect(bounds.right, closeTo(250, 0.0001));
    expect(bounds.bottom, closeTo(75, 0.0001));
  });

  test('selection ignores unknown IDs and returns null when none resolve', () {
    final document = LayoutDocument(id: 'selection-empty', nodes: []);
    expect(EditorSelection(['missing']).boundsIn(document), isNull);
  });
}

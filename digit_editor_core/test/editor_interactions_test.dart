import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor_core/digit_editor_core.dart';
import 'package:test/test.dart';

LayoutNode node(String id, double x, double y, {double width = 20, double height = 10}) =>
    LayoutNode(
      id: id,
      kind: 'example.shape',
      geometry: LayoutRect(left: x, top: y, width: width, height: height),
    );

void main() {
  group('LayoutViewport', () {
    test('round trips world and screen coordinates', () {
      final viewport = LayoutViewport(
        translation: const LayoutPoint(30, 50),
        scale: 2,
      );
      const world = LayoutPoint(12, 8);
      expect(viewport.screenToWorld(viewport.worldToScreen(world)), world);
    });

    test('zoom preserves the world point under the screen anchor', () {
      final viewport = LayoutViewport(
        translation: const LayoutPoint(10, 20),
        scale: 1,
      );
      const anchor = LayoutPoint(100, 120);
      final before = viewport.screenToWorld(anchor);
      final after = viewport.zoomAt(2, anchor);
      expect(after.screenToWorld(anchor), before);
      expect(after.scale, 2);
    });

    test('clamps zoom and rejects invalid scale bounds', () {
      final viewport = LayoutViewport(minScale: 0.5, maxScale: 3);
      expect(viewport.zoomAt(9, const LayoutPoint(0, 0)).scale, 3);
      expect(() => LayoutViewport(scale: 0), throwsArgumentError);
    });
  });

  group('EditorSelection', () {
    test('deduplicates IDs and computes selected bounds', () {
      final document = LayoutDocument(
        id: 'layout',
        nodes: [node('a', 0, 0), node('b', 30, 20)],
      );
      final selection = EditorSelection(['a', 'a', 'b']);
      expect(selection.nodeIds, ['a', 'b']);
      expect(selection.boundsIn(document),
          const LayoutRect(left: 0, top: 0, width: 50, height: 30));
      expect(selection.toggle('a').nodeIds, ['b']);
    });
  });

  group('LayoutGesture', () {
    test('multi-node move is recomputed from base and commits as one step', () {
      final initial = LayoutDocument(
        id: 'layout',
        nodes: [node('a', 0, 0), node('b', 30, 20)],
      );
      final history = LayoutDocumentHistory(initial);
      final gesture = LayoutGesture.move(
        document: initial,
        selection: EditorSelection(['a', 'b']),
        snapSettings: LayoutSnapSettings(gridSize: 10),
      );

      gesture.updateMove(13, 7);
      final draft = gesture.updateMove(17, 12);
      expect(draft.nodeById('a')!.geometry.position, const LayoutPoint(20, 10));
      expect(draft.nodeById('b')!.geometry.position, const LayoutPoint(50, 30));
      expect(history.current, initial);
      history.commit(gesture.finish());
      expect(history.current.revision, 1);
      expect(history.canUndo, isTrue);
    });

    test('disabled grid snapping preserves fractional move deltas', () {
      final initial = LayoutDocument(
        id: 'layout',
        nodes: [node('a', 10, 10)],
      );
      final gesture = LayoutGesture.move(
        document: initial,
        selection: EditorSelection(['a']),
        snapSettings: LayoutSnapSettings(gridSize: 10, snapToGrid: false),
      );

      final draft = gesture.updateMove(5.25, 3.75);
      expect(
        draft.nodeById('a')!.geometry.position,
        const LayoutPoint(15.25, 13.75),
      );
    });

    test('resize snaps origin and preserves dimensions', () {
      final initial = LayoutDocument(id: 'layout', nodes: [node('a', 0, 0)]);
      final gesture = LayoutGesture.move(
        document: initial,
        selection: EditorSelection(['a']),
        snapSettings: LayoutSnapSettings(gridSize: 8),
      );
      final draft = gesture.updateResize(
        'a',
        const LayoutRect(left: 9, top: 17, width: 41, height: 22),
      );
      expect(draft.nodeById('a')!.geometry,
          const LayoutRect(left: 8, top: 16, width: 41, height: 22));
    });

    test('cancel discards draft and finished gestures reject further input', () {
      final initial = LayoutDocument(id: 'layout', nodes: [node('a', 0, 0)]);
      final gesture = LayoutGesture.move(
        document: initial,
        selection: EditorSelection(['a']),
        snapSettings: LayoutSnapSettings(),
      );
      gesture.updateMove(5, 5);
      expect(gesture.cancel(), initial);
      expect(() => gesture.updateMove(1, 1), throwsStateError);
    });
  });
}

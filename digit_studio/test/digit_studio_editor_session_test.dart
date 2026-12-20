import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture() => {
  'id': 'factory-a',
  'name': 'Factory A',
  'domainType': 'factory',
  'canvasSize': {'width': 100, 'depth': 60},
  'gridSize': 0.5,
  'updatedAt': '2026-12-18T10:00:00.000Z',
  'futureRootField': {'vendor': 'extension-x'},
  'elements': [
    {
      'id': 'machine-01',
      'typeId': 'factory.machine',
      'label': 'Machine 01',
      'position': {'x': 5, 'y': 8},
      'size': {'width': 4, 'depth': 3},
      'parentId': 'production-zone',
      'status': 'available',
      'futureElementField': 'keep-me',
    },
  ],
};

void main() {
  group('DigitStudioEditorSession', () {
    test('commits one immutable document revision with its sidecar', () {
      final session = DigitStudioEditorSession.openJson(_fixture());
      final next = session.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 15,
            top: 18,
            width: 4,
            height: 3,
          ),
        ),
      });

      final committed = session.commit(next, expectedRevision: 0);
      final json = committed.toStudioJson();
      final element = (json['elements'] as List).single as Map;

      expect(session.document.revision, 1);
      expect(session.canUndo, isTrue);
      expect(json['futureRootField'], {'vendor': 'extension-x'});
      expect(element['futureElementField'], 'keep-me');
      expect(element['parentId'], 'production-zone');
      expect((element['position'] as Map)['x'], 15);
    });

    test('undo and redo retain the paired Studio sidecar', () {
      final session = DigitStudioEditorSession.openJson(_fixture());
      final moved = session.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 20,
            top: 24,
            width: 4,
            height: 3,
          ),
        ),
      });
      session.commit(moved, expectedRevision: 0);

      final undone = session.undo().toStudioJson();
      final undoElement = (undone['elements'] as List).single as Map;
      expect((undoElement['position'] as Map)['x'], 5);
      expect(undoElement['futureElementField'], 'keep-me');
      expect(session.canRedo, isTrue);

      final redone = session.redo().toStudioJson();
      final redoElement = (redone['elements'] as List).single as Map;
      expect((redoElement['position'] as Map)['x'], 20);
      expect(redoElement['futureElementField'], 'keep-me');
    });

    test('rejects stale editor operations without changing the session', () {
      final session = DigitStudioEditorSession.openJson(_fixture());
      final next = session.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 10,
            top: 8,
            width: 4,
            height: 3,
          ),
        ),
      });

      expect(
        () => session.commit(next, expectedRevision: 7),
        throwsStateError,
      );
      expect(session.document.revision, 0);
      expect(session.canUndo, isFalse);
    });

    test('sidecar hierarchy changes share Core revision and undo history', () {
      final source = _fixture();
      (source['elements'] as List).add({
        'id': 'assembly-zone',
        'typeId': 'factory.zone',
        'label': 'Assembly zone',
        'position': {'x': 0, 'y': 0},
        'size': {'width': 30, 'depth': 20},
      });
      final session = DigitStudioEditorSession.openJson(source);

      final changed = session.setParent(
        'machine-01',
        'assembly-zone',
        expectedRevision: 0,
      );
      var elements = changed.toStudioJson()['elements'] as List;
      var machine = elements.firstWhere((item) => item['id'] == 'machine-01') as Map;
      expect(machine['parentId'], 'assembly-zone');
      expect(session.document.revision, 1);
      expect(session.canUndo, isTrue);

      final undone = session.undo();
      elements = undone.toStudioJson()['elements'] as List;
      machine = elements.firstWhere((item) => item['id'] == 'machine-01') as Map;
      expect(machine['parentId'], 'production-zone');
      expect(session.document.revision, 2);
      expect(session.canRedo, isTrue);

      final redone = session.redo();
      elements = redone.toStudioJson()['elements'] as List;
      machine = elements.firstWhere((item) => item['id'] == 'machine-01') as Map;
      expect(machine['parentId'], 'assembly-zone');
      expect(session.document.revision, 3);

      expect(
        () => session.setParent(
          'assembly-zone',
          'machine-01',
          expectedRevision: 3,
        ),
        throwsArgumentError,
      );
      expect(session.document.revision, 3);
    });

    test('rejects a different document identity', () {
      final session = DigitStudioEditorSession.openJson(_fixture());
      final other = LayoutDocument(id: 'other-layout', nodes: const []);

      expect(
        () => session.commit(other, expectedRevision: 0),
        throwsArgumentError,
      );
      expect(session.document.id, 'factory-a');
    });
  });
}

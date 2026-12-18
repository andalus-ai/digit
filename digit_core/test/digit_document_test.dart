import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

LayoutNode node(
  String id, {
  String? domainEntityId,
  double x = 0,
  Map<String, Object?> properties = const {},
}) =>
    LayoutNode(
      id: id,
      kind: 'restaurant.table',
      domainEntityId: domainEntityId,
      geometry: LayoutRect(left: x, top: 0, width: 80, height: 60),
      properties: properties,
    );

void main() {
  test('DigitTransform has a canonical name and LayoutTransform alias', () {
    const canonical = DigitTransform(rotationDegrees: 90, pivotX: 0.25);
    const compatible = LayoutTransform(rotationDegrees: 90, pivotX: 0.25);

    expect(canonical, compatible);
    expect(canonical.copyWith(pivotY: 0.75),
        const DigitTransform(rotationDegrees: 90, pivotX: 0.25, pivotY: 0.75));
    expect(canonical.validated(), same(canonical));
  });

  group('LayoutDocument', () {
    test('adds, updates, removes and reorders nodes immutably', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a'), node('b')]);
      final added = initial.addNode(node('c'));
      expect(initial.nodes.map((n) => n.id), ['a', 'b']);
      expect(added.nodes.map((n) => n.id), ['a', 'b', 'c']);
      expect(added.revision, 1);

      final updated = added.updateNode(node('b', x: 42));
      expect(updated.nodeById('b')!.geometry.left, 42);
      final reordered = updated.reorderNode('c', 0);
      expect(reordered.nodes.map((n) => n.id), ['c', 'a', 'b']);
      final removed = reordered.removeNode('a');
      expect(removed.nodes.map((n) => n.id), ['c', 'b']);
      expect(removed.revision, 4);
    });

    test('reorders all layers atomically and validates exact permutations', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a'), node('b'), node('c')]);
      final reordered = initial.reorderNodes(['c', 'a', 'b']);
      expect(reordered.nodes.map((n) => n.id), ['c', 'a', 'b']);
      expect(reordered.revision, 1);
      expect(initial.nodes.map((n) => n.id), ['a', 'b', 'c']);
      expect(reordered.reorderNodes(['c', 'a', 'b']), same(reordered));
      expect(() => initial.reorderNodes(['a', 'a', 'c']), throwsArgumentError);
    });

    test('duplicate gets new editor identity and clears domain entity link', () {
      final initial = LayoutDocument(
        id: 'floor-a',
        nodes: [node('editor-1', domainEntityId: 'table-123')],
      );
      final duplicate = initial.duplicateNode(
        'editor-1',
        newNodeId: 'editor-2',
        offsetX: 12,
        offsetY: 8,
      );
      final copy = duplicate.nodeById('editor-2')!;
      expect(copy.domainEntityId, isNull);
      expect(copy.geometry.left, 12);
      expect(copy.geometry.top, 8);
      expect(initial.nodeById('editor-1')!.domainEntityId, 'table-123');
    });

    test('duplicates and deletes multiple objects in one revision', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a'), node('b'), node('c')]);
      final duplicated = initial.duplicateNodes({'a': 'a-copy', 'b': 'b-copy'});
      expect(duplicated.revision, 1);
      expect(duplicated.nodes.map((node) => node.id), ['a', 'b', 'c', 'a-copy', 'b-copy']);
      expect(duplicated.nodeById('a-copy')!.domainEntityId, isNull);
      expect(duplicated.nodeById('a-copy')!.geometry.left, 16);
      final deleted = duplicated.removeNodes(['a-copy', 'b-copy']);
      expect(deleted.revision, 2);
      expect(deleted.nodes.map((node) => node.id), ['a', 'b', 'c']);
      expect(() => initial.duplicateNodes({'a': 'b'}), throwsArgumentError);
    });

    test('renames, groups and ungroups nodes in atomic immutable updates', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a'), node('b'), node('c')]);
      final renamed = initial.renameNode('a', 'Window table');
      expect(renamed.nodeById('a')!.name, 'Window table');
      expect(initial.nodeById('a')!.name, isNull);
      expect(() => initial.renameNode('a', '  '), throwsArgumentError);
      final grouped = renamed.groupNodes(['a', 'b'], groupId: 'group-1');
      expect(grouped.revision, 2);
      expect(grouped.nodeById('a')!.groupId, 'group-1');
      expect(grouped.nodeById('b')!.groupId, 'group-1');
      expect(grouped.nodeById('c')!.groupId, isNull);
      expect(() => grouped.groupNodes(['a'], groupId: 'bad'), throwsArgumentError);
      final ungrouped = grouped.ungroupNodes('group-1');
      expect(ungrouped.revision, 3);
      expect(ungrouped.nodes.every((node) => node.groupId == null), isTrue);
      expect(ungrouped.ungroupNodes('missing'), same(ungrouped));
      final twoGroups = grouped.groupNodes(['c', 'a'], groupId: 'group-2');
      final allUngrouped = twoGroups.ungroupGroups(['group-1', 'group-2']);
      expect(allUngrouped.revision, twoGroups.revision + 1);
      expect(allUngrouped.nodes.every((node) => node.groupId == null), isTrue);
    });

    test('applies multi-node geometry and rotation as one revision', () {
      final initial = LayoutDocument(id: 'floor-transform', nodes: [
        node('a', properties: {'image': {'asset': 'immutable-v2'}}),
        node('b', x: 100),
      ]);
      final next = initial.transformNodes({
        'a': LayoutNodeTransformPatch(
          geometry: const LayoutRect(left: 20, top: 30, width: 90, height: 70),
          transform: const LayoutTransform(rotationDegrees: 45, pivotX: 0.25, pivotY: 0.75),
        ),
        'b': LayoutNodeTransformPatch(
          transform: const LayoutTransform(rotationDegrees: 90),
        ),
      });
      expect(next.revision, 1);
      expect(next.nodeById('a')!.geometry.left, 20);
      expect(next.nodeById('a')!.transform.rotationDegrees, 45);
      expect(next.nodeById('a')!.transform.pivotX, 0.25);
      expect(next.nodeById('b')!.transform.rotationDegrees, 90);
      expect(next.nodeById('a')!.properties, {'image': {'asset': 'immutable-v2'}});
      expect(initial.nodeById('a')!.transform.rotationDegrees, 0);
      expect(initial.transformNodes({}), same(initial));
      expect(
        () => initial.transformNodes({
          'missing': const LayoutNodeTransformPatch(
            transform: LayoutTransform(rotationDegrees: 1),
          ),
        }),
        throwsArgumentError,
      );
    });

    test('computes rotated visual bounds around a normalized pivot', () {
      final rotated = LayoutNode(
        id: 'rotated',
        kind: 'shape.rect',
        geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 50),
        transform: const LayoutTransform(rotationDegrees: 90),
      );
      expect(rotated.visualBounds.left, closeTo(25, 0.0001));
      expect(rotated.visualBounds.top, closeTo(-25, 0.0001));
      expect(rotated.visualBounds.width, closeTo(50, 0.0001));
      expect(rotated.visualBounds.height, closeTo(100, 0.0001));
      expect(rotated.transformedCorners, hasLength(4));
    });

    test('rotates a group around its shared visual center atomically', () {
      final before = LayoutDocument(id: 'group-rotation', nodes: [
        LayoutNode(
          id: 'left', kind: 'shape.rect',
          geometry: const LayoutRect(left: 0, top: 0, width: 100, height: 50),
        ),
        LayoutNode(
          id: 'right', kind: 'shape.rect',
          geometry: const LayoutRect(left: 200, top: 0, width: 100, height: 50),
        ),
      ]);
      final after = before.rotateNodes(['left', 'right'], 90);
      expect(after.revision, 1);
      expect(after.nodeById('left')!.transform.rotationDegrees, 90);
      expect(after.nodeById('right')!.transform.rotationDegrees, 90);
      expect(after.nodeById('left')!.geometry.left, closeTo(100, 0.0001));
      expect(after.nodeById('left')!.geometry.top, closeTo(-100, 0.0001));
      expect(after.nodeById('right')!.geometry.left, closeTo(100, 0.0001));
      expect(after.nodeById('right')!.geometry.top, closeTo(100, 0.0001));
      expect(before.nodeById('left')!.transform.rotationDegrees, 0);
      expect(() => before.rotateNodes(['left', 'missing'], 15), throwsArgumentError);
      expect(before.rotateNodes(['left'], 0), same(before));
    });

    test('rejects non-finite rotation and invalid normalized pivots', () {
      expect(
        () => node('bad-angle').copyWith(
          transform: const LayoutTransform(rotationDegrees: double.infinity),
        ),
        throwsArgumentError,
      );
      expect(
        () => node('bad-pivot').copyWith(
          transform: const LayoutTransform(pivotX: -0.1),
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicate IDs and unknown node operations', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a')]);
      expect(() => initial.addNode(node('a')), throwsArgumentError);
      expect(() => initial.removeNode('missing'), throwsStateError);
      expect(
        () => LayoutDocument(id: 'floor-a', nodes: [node('x'), node('x')]),
        throwsArgumentError,
      );
    });

    test('visibility and locking are immutable node metadata', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [
        LayoutNode(
          id: 'a', kind: 'restaurant.table',
          geometry: const LayoutRect(left: 0, top: 0, width: 80, height: 60),
        ),
      ]);
      final hidden = initial.updateNode(
        initial.nodeById('a')!.copyWith(isVisible: false, isLocked: true),
      );
      expect(initial.nodeById('a')!.isVisible, isTrue);
      expect(initial.nodeById('a')!.isLocked, isFalse);
      expect(hidden.nodeById('a')!.isVisible, isFalse);
      expect(hidden.nodeById('a')!.isLocked, isTrue);
      expect(hidden.revision, 1);
      final duplicate = hidden.duplicateNode('a', newNodeId: 'b');
      expect(duplicate.nodeById('b')!.isVisible, isTrue);
      expect(duplicate.nodeById('b')!.isLocked, isFalse);
    });

    test('opaque extension properties are defensively copied', () {
      final original = LayoutNode(
        id: 'n1',
        kind: 'vendor.shape.v2',
        geometry: const LayoutRect(left: 1, top: 2, width: 3, height: 4),
        properties: {'vendor': {'enabled': true}},
      );
      final copy = original.properties;
      (copy['vendor'] as Map)['enabled'] = false;
      expect((original.properties['vendor'] as Map)['enabled'], isTrue);
    });
  });

  group('LayoutDocumentHistory', () {
    test('undo and redo restore snapshots with monotonic revisions', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a')]);
      final history = LayoutDocumentHistory(initial);
      history.commit(initial.addNode(node('b')));
      history.commit(history.current.addNode(node('c')));

      expect(history.current.revision, 2);
      expect(history.undo().nodes.map((n) => n.id), ['a', 'b']);
      expect(history.current.revision, 3);
      expect(history.undo().nodes.map((n) => n.id), ['a']);
      expect(history.current.revision, 4);
      expect(history.redo().nodes.map((n) => n.id), ['a', 'b']);
      expect(history.current.revision, 5);
      expect(history.canRedo, isTrue);
      expect(history.redo().nodes.map((n) => n.id), ['a', 'b', 'c']);
      expect(history.current.revision, 6);
      expect(history.canRedo, isFalse);
    });

    test('multi-node transform commit is one undo and redo step', () {
      final initial = LayoutDocument(id: 'floor-history-transform', nodes: [
        node('a'),
        node('b', x: 100),
      ]);
      final history = LayoutDocumentHistory(initial);
      final committed = history.commitTransforms({
        'a': const LayoutNodeTransformPatch(
          transform: LayoutTransform(rotationDegrees: 45),
        ),
        'b': const LayoutNodeTransformPatch(
          geometry: LayoutRect(left: 120, top: 30, width: 80, height: 60),
          transform: LayoutTransform(rotationDegrees: 90),
        ),
      });
      expect(committed.revision, 1);
      expect(history.canUndo, isTrue);
      expect(history.undo().nodes.map((n) => n.transform.rotationDegrees), [0, 0]);
      expect(history.current.revision, 2);
      final redone = history.redo();
      expect(redone.nodes.map((n) => n.transform.rotationDegrees), [45, 90]);
      expect(redone.nodeById('b')!.geometry.left, 120);
      expect(redone.revision, 3);
    });

    test('group rotation is one undo and redo step', () {
      final history = LayoutDocumentHistory(LayoutDocument(
        id: 'history-group-rotate',
        nodes: [
          node('left'),
          node('right', x: 100),
        ],
      ));
      final rotated = history.commitRotation(['left', 'right'], 30);
      expect(rotated.revision, 1);
      expect(rotated.nodes.map((item) => item.transform.rotationDegrees), [30, 30]);
      final undone = history.undo();
      expect(undone.nodes.map((item) => item.transform.rotationDegrees), [0, 0]);
      final redone = history.redo();
      expect(redone.nodes.map((item) => item.transform.rotationDegrees), [30, 30]);
    });

    test('new commit clears redo history', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a')]);
      final history = LayoutDocumentHistory(initial);
      history.commit(initial.addNode(node('b')));
      history.undo();
      history.commit(history.current.addNode(node('c')));
      expect(history.canRedo, isFalse);
      expect(history.current.nodes.map((n) => n.id), ['a', 'c']);
    });

    test('rejects a different document and stale revisions', () {
      final initial = LayoutDocument(id: 'floor-a', nodes: [node('a')]);
      final history = LayoutDocumentHistory(initial);
      expect(
        () => history.commit(LayoutDocument(id: 'other', nodes: [])),
        throwsArgumentError,
      );
      expect(() => history.commit(initial), throwsArgumentError);
    });
  });

  group('canonical Digit model names', () {
    test('constructs Digit types while retaining Layout compatibility aliases', () {
      final node = DigitNode(
        id: 'canonical-node',
        kind: 'shape.rect',
        geometry: const LayoutRect(left: 1, top: 2, width: 3, height: 4),
      );
      final document = DigitDocument(id: 'canonical-document', nodes: [node]);
      expect(document.nodeById('canonical-node'), isA<LayoutNode>());
      expect(document, isA<LayoutDocument>());
      final patch = const DigitNodeTransformPatch(
        transform: LayoutTransform(rotationDegrees: 15),
      );
      expect(patch, isA<LayoutNodeTransformPatch>());
      final history = DigitDocumentHistory(document);
      expect(history.current.id, 'canonical-document');
      expect(history.current.nodes.single.id, 'canonical-node');
    });
  });
}

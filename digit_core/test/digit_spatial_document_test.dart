import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  DigitSpatialNode node(
    String id, {
    String? parentId,
    DigitVector3 translation = DigitVector3.zero,
  }) => DigitSpatialNode(
    id: id,
    kind: 'shape.box',
    parentId: parentId,
    geometry: DigitSpatialGeometry(
      footprintWidth: 2,
      footprintDepth: 3,
      transform: DigitSpatialTransform(translation: translation),
    ),
  );

  group('DigitSpatialDocument', () {
    final frame = DigitSpatialCoordinateFrame(id: 'site-local', unit: 'm');

    test('requires an explicit coordinate frame and keeps node hierarchy', () {
      final document = DigitSpatialDocument(
        id: 'site-1',
        coordinateFrame: frame,
        nodes: [
          node('building'),
          node('room', parentId: 'building'),
          node('table', parentId: 'room'),
        ],
      );
      expect(document.coordinateFrame.unit, 'm');
      expect(document.nodeById('table')!.parentId, 'room');
    });

    test('rejects duplicate IDs, missing parents and self-parenting', () {
      expect(
        () => DigitSpatialDocument(
          id: 'duplicate',
          coordinateFrame: frame,
          nodes: [node('same'), node('same')],
        ),
        throwsArgumentError,
      );
      expect(
        () => DigitSpatialDocument(
          id: 'missing-parent',
          coordinateFrame: frame,
          nodes: [node('child', parentId: 'missing')],
        ),
        throwsArgumentError,
      );
      expect(
        () => DigitSpatialDocument(
          id: 'self-parent',
          coordinateFrame: frame,
          nodes: [node('same', parentId: 'same')],
        ),
        throwsArgumentError,
      );
    });

    test('rejects multi-node parent cycles', () {
      expect(
        () => DigitSpatialDocument(
          id: 'cycle',
          coordinateFrame: frame,
          nodes: [
            node('a', parentId: 'b'),
            node('b', parentId: 'c'),
            node('c', parentId: 'a'),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('composes parent and child transforms in documented order', () {
      final document = DigitSpatialDocument(
        id: 'composition',
        coordinateFrame: frame,
        nodes: [
          node('root', translation: const DigitVector3(10, 0, 0)),
          node(
            'child',
            parentId: 'root',
            translation: const DigitVector3(2, 3, 4),
          ),
        ],
      );
      expect(
        document.worldMatrixFor('child').transformPoint(DigitVector3.zero),
        const DigitVector3(12, 3, 4),
      );
    });

    test(
      'retains shear in composed affine matrices instead of decomposing it',
      () {
        final quarterTurn = DigitQuaternion(
          0,
          0,
          0.7071067811865475,
          0.7071067811865476,
        );
        final document = DigitSpatialDocument(
          id: 'affine',
          coordinateFrame: frame,
          nodes: [
            DigitSpatialNode(
              id: 'parent',
              kind: 'shape.box',
              geometry: const DigitSpatialGeometry(
                footprintWidth: 2,
                footprintDepth: 2,
                transform: DigitSpatialTransform(scale: DigitVector3(2, 1, 1)),
              ),
            ),
            DigitSpatialNode(
              id: 'child',
              kind: 'shape.box',
              parentId: 'parent',
              geometry: DigitSpatialGeometry(
                footprintWidth: 1,
                footprintDepth: 1,
                transform: DigitSpatialTransform(rotation: quarterTurn),
              ),
            ),
          ],
        );
        final matrix = document.worldMatrixFor('child');
        expect(matrix.values[0], closeTo(0, 1e-9));
        expect(matrix.values[1].abs(), closeTo(2, 1e-9));
        expect(matrix.values[4].abs(), closeTo(1, 1e-9));
        expect(matrix.values[5], closeTo(0, 1e-9));
      },
    );
  });

  group('DigitSpatialDocumentCodec', () {
    test('round-trips explicit frame, hierarchy and spatial geometry', () {
      final source = DigitSpatialDocument(
        id: 'codec',
        coordinateFrame: DigitSpatialCoordinateFrame(
          id: 'warehouse-grid',
          unit: 'mm',
        ),
        nodes: [
          node('parent'),
          DigitSpatialNode(
            id: 'child',
            kind: 'warehouse.rack',
            parentId: 'parent',
            geometry: const DigitSpatialGeometry(
              footprintWidth: 2400,
              footprintDepth: 900,
              height: 3200,
              capability: DigitSpatialGeometryCapability.volumetric,
              transform: DigitSpatialTransform(
                translation: DigitVector3(100, 200, 0),
              ),
            ),
            properties: {
              'vendor': {'bayCount': 4},
            },
          ),
        ],
      );
      final encoded = DigitSpatialDocumentCodec.encode(source);
      expect(encoded['schema'], spatialDocumentSchema);
      expect(encoded['schemaVersion'], spatialDocumentSchemaVersion);
      expect(
        DigitSpatialDocumentCodec.decode(encoded).nodes,
        orderedEquals(source.nodes),
      );
      expect(
        DigitSpatialDocumentCodec.decodeString(
          DigitSpatialDocumentCodec.encodeString(source, pretty: true),
        ).coordinateFrame,
        source.coordinateFrame,
      );
    });

    test('rejects unsupported versions and malformed hierarchy', () {
      final valid = DigitSpatialDocumentCodec.encode(
        DigitSpatialDocument(
          id: 'invalid-test',
          coordinateFrame: DigitSpatialCoordinateFrame(
            id: 'frame',
            unit: 'logical',
          ),
          nodes: [node('root')],
        ),
      );
      expect(
        () => DigitSpatialDocumentCodec.decode({...valid, 'schemaVersion': 3}),
        throwsUnsupportedError,
      );
      final data = valid['document'] as Map<String, Object?>;
      final malformedDocument = {
        ...data,
        'nodes': [
          {
            ...((data['nodes'] as List).single as Map<String, Object?>),
            'parentId': 'missing',
          },
        ],
      };
      expect(
        () => DigitSpatialDocumentCodec.decode({
          ...valid,
          'document': malformedDocument,
        }),
        throwsFormatException,
      );
    });
  });

  group('v1 to v2 migration', () {
    test(
      'preserves IDs, planar extents, pivoted rotation and opaque properties',
      () {
        final source = DigitDocument(
          id: 'legacy-floor',
          nodes: [
            DigitNode(
              id: 'rotated-table',
              kind: 'restaurant.table',
              geometry: const DigitRect(left: 0, top: 0, width: 2, height: 2),
              transform: const DigitTransform(
                rotationDegrees: 90,
                pivotX: 0.5,
                pivotY: 0.5,
              ),
              properties: {'shape': 'round'},
            ),
          ],
        );
        final migrated = migrateDigitDocumentV1ToSpatialV2(
          source,
          coordinateFrame: DigitSpatialCoordinateFrame(
            id: 'legacy-plan',
            unit: 'logical',
          ),
        );
        final migratedNode = migrated.nodes.single;
        expect(migratedNode.id, 'rotated-table');
        expect(migratedNode.geometry.footprintWidth, 2);
        expect(migratedNode.geometry.footprintDepth, 2);
        expect(migratedNode.geometry.height, isNull);
        expect(migratedNode.properties, {'shape': 'round'});
        final migratedOrigin = migrated
            .worldMatrixFor(migratedNode.id)
            .transformPoint(DigitVector3.zero);
        expect(migratedOrigin.x, closeTo(2, 1e-9));
        expect(migratedOrigin.y, closeTo(0, 1e-9));
      },
    );

    test('does not infer parent links or physical units', () {
      final source = DigitDocument(
        id: 'legacy',
        nodes: [
          DigitNode(
            id: 'one',
            kind: 'shape.rect',
            geometry: const DigitRect(left: 5, top: 7, width: 10, height: 20),
          ),
        ],
      );
      final migrated = migrateDigitDocumentV1ToSpatialV2(
        source,
        coordinateFrame: DigitSpatialCoordinateFrame(
          id: 'host-defined',
          unit: 'logical',
        ),
      );
      expect(migrated.nodes.single.parentId, isNull);
      expect(migrated.nodes.single.geometry.height, isNull);
      expect(migrated.coordinateFrame.unit, 'logical');
    });
  });

  group('atomic spatial reparent operations', () {
    final frame = DigitSpatialCoordinateFrame(id: 'reparent-frame', unit: 'm');

    DigitSpatialNode spatialNode(
      String id, {
      String? parentId,
      DigitSpatialTransform transform = const DigitSpatialTransform(),
    }) => DigitSpatialNode(
      id: id,
      kind: 'shape.box',
      parentId: parentId,
      geometry: DigitSpatialGeometry(
        footprintWidth: 1,
        footprintDepth: 1,
        transform: transform,
      ),
    );

    test('preserve-local changes parent without rewriting local TRS', () {
      final source = DigitSpatialDocument(
        id: 'preserve-local',
        coordinateFrame: frame,
        nodes: [
          spatialNode(
            'parent',
            transform: const DigitSpatialTransform(
              translation: DigitVector3(20, 0, 0),
            ),
          ),
          spatialNode(
            'child',
            transform: const DigitSpatialTransform(
              translation: DigitVector3(10, 0, 0),
            ),
          ),
        ],
      );

      final result = source.reparentNodes({'child': 'parent'});
      expect(result.nodeById('child')!.parentId, 'parent');
      expect(
        result.nodeById('child')!.geometry.transform.translation,
        const DigitVector3(10, 0, 0),
      );
      expect(
        result.worldMatrixFor('child').transformPoint(DigitVector3.zero),
        const DigitVector3(30, 0, 0),
      );
      expect(source.nodeById('child')!.parentId, isNull);
    });

    test('preserve-world computes a new local transform', () {
      final source = DigitSpatialDocument(
        id: 'preserve-world',
        coordinateFrame: frame,
        nodes: [
          spatialNode(
            'parent',
            transform: const DigitSpatialTransform(
              translation: DigitVector3(20, 0, 0),
            ),
          ),
          spatialNode(
            'child',
            transform: const DigitSpatialTransform(
              translation: DigitVector3(10, 4, 2),
            ),
          ),
        ],
      );

      final before = source.worldMatrixFor('child');
      final result = source.reparentNodes({
        'child': 'parent',
      }, mode: DigitSpatialReparentMode.preserveWorld);
      expect(
        result.worldMatrixFor('child').transformPoint(DigitVector3.zero),
        before.transformPoint(DigitVector3.zero),
      );
      expect(
        result.nodeById('child')!.geometry.transform.translation,
        const DigitVector3(-10, 4, 2),
      );
    });

    test(
      'batch reparent validates the final graph independent of map order',
      () {
        final source = DigitSpatialDocument(
          id: 'batch',
          coordinateFrame: frame,
          nodes: [spatialNode('root'), spatialNode('a'), spatialNode('b')],
        );

        final first = source.reparentNodes({'a': 'b', 'b': 'root'});
        final second = source.reparentNodes({'b': 'root', 'a': 'b'});
        expect(first.nodes, orderedEquals(second.nodes));
        expect(first.nodeById('a')!.parentId, 'b');
        expect(first.nodeById('b')!.parentId, 'root');
      },
    );

    test('preserve-world rejects shear atomically', () {
      final quarterTurn = DigitQuaternion(
        0,
        0,
        0.3826834323650898,
        0.9238795325112867,
      );
      final source = DigitSpatialDocument(
        id: 'shear-reparent',
        coordinateFrame: frame,
        nodes: [
          spatialNode(
            'parent',
            transform: const DigitSpatialTransform(
              scale: DigitVector3(2, 1, 1),
              rotation: DigitQuaternion(
                0,
                0,
                0.3826834323650898,
                0.9238795325112867,
              ),
            ),
          ),
          spatialNode('child'),
        ],
      );

      expect(
        () => source.reparentNodes({
          'child': 'parent',
        }, mode: DigitSpatialReparentMode.preserveWorld),
        throwsStateError,
      );
      expect(source.nodeById('child')!.parentId, isNull);
    });

    test('matrix inverse round-trips points and rejects singular matrices', () {
      final matrix = DigitMatrix4.fromTransform(
        const DigitSpatialTransform(
          translation: DigitVector3(3, -2, 5),
          rotation: DigitQuaternion(
            0,
            0,
            0.3826834323650898,
            0.9238795325112867,
          ),
          scale: DigitVector3(2, 3, 4),
        ),
      );
      const point = DigitVector3(7, 8, 9);
      final restored = matrix.inverse().transformPoint(
        matrix.transformPoint(point),
      );
      expect(restored.x, closeTo(point.x, 1e-9));
      expect(restored.y, closeTo(point.y, 1e-9));
      expect(restored.z, closeTo(point.z, 1e-9));
      expect(
        () => DigitMatrix4(List<double>.filled(16, 0)).inverse(),
        throwsStateError,
      );
    });
  });

  group('atomic spatial deletion and subtree duplication', () {
    final frame = DigitSpatialCoordinateFrame(
      id: 'delete-duplicate',
      unit: 'm',
    );

    DigitSpatialNode item(
      String id, {
      String? parentId,
      String? domainEntityId,
    }) => DigitSpatialNode(
      id: id,
      kind: 'shape.box',
      parentId: parentId,
      domainEntityId: domainEntityId ?? 'entity-$id',
      geometry: const DigitSpatialGeometry(
        footprintWidth: 2,
        footprintDepth: 3,
      ),
      properties: {'source': id},
    );

    test('rejects deleting a parent with surviving children', () {
      final source = DigitSpatialDocument(
        id: 'delete-reject',
        coordinateFrame: frame,
        nodes: [
          item('root'),
          item('child', parentId: 'root'),
        ],
      );

      expect(
        () => source.removeNodes({
          'root',
        }, mode: DigitSpatialDeleteMode.rejectIfChildren),
        throwsStateError,
      );
      expect(source.nodes, hasLength(2));
    });

    test('cascade deletion removes all descendants atomically', () {
      final source = DigitSpatialDocument(
        id: 'delete-cascade',
        coordinateFrame: frame,
        nodes: [
          item('root'),
          item('child', parentId: 'root'),
          item('grandchild', parentId: 'child'),
          item('unrelated'),
        ],
      );

      final result = source.removeNodes({
        'root',
      }, mode: DigitSpatialDeleteMode.cascade);
      expect(result.nodes.map((node) => node.id), ['unrelated']);
      expect(source.nodes, hasLength(4));
    });

    test('duplicates complete subtrees and remaps internal parent IDs', () {
      final source = DigitSpatialDocument(
        id: 'duplicate-subtree',
        coordinateFrame: frame,
        nodes: [
          item('root'),
          item('child', parentId: 'root'),
          item('grandchild', parentId: 'child'),
          item('unrelated'),
        ],
      );

      final result = source.duplicateSubtrees({
        'root',
        'child',
      }, createId: (sourceId) => 'copy-$sourceId');
      expect(result.idMap, {
        'root': 'copy-root',
        'child': 'copy-child',
        'grandchild': 'copy-grandchild',
      });
      expect(result.document.nodeById('copy-root')!.parentId, isNull);
      expect(result.document.nodeById('copy-child')!.parentId, 'copy-root');
      expect(
        result.document.nodeById('copy-grandchild')!.parentId,
        'copy-child',
      );
      expect(result.document.nodeById('copy-root')!.domainEntityId, isNull);
      expect(result.document.nodeById('copy-child')!.properties, {
        'source': 'child',
      });
      expect(source.nodes, hasLength(4));
    });

    test(
      'duplicating a child makes it a root unless a destination is given',
      () {
        final source = DigitSpatialDocument(
          id: 'duplicate-child',
          coordinateFrame: frame,
          nodes: [
            item('parent'),
            item('child', parentId: 'parent'),
          ],
        );

        final detached = source.duplicateSubtrees({
          'child',
        }, createId: (_) => 'detached-child');
        expect(detached.document.nodeById('detached-child')!.parentId, isNull);

        final attached = source.duplicateSubtrees(
          {'child'},
          createId: (_) => 'attached-child',
          parentId: 'parent',
        );
        expect(
          attached.document.nodeById('attached-child')!.parentId,
          'parent',
        );
      },
    );

    test('rejects duplicate IDs before returning any changed snapshot', () {
      final source = DigitSpatialDocument(
        id: 'duplicate-invalid',
        coordinateFrame: frame,
        nodes: [
          item('root'),
          item('child', parentId: 'root'),
        ],
      );

      expect(
        () => source.duplicateSubtrees({'root'}, createId: (_) => 'root'),
        throwsArgumentError,
      );
      expect(source.nodes, hasLength(2));
    });
  });
}

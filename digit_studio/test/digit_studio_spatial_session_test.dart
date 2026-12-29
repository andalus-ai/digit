import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _legacyFixture() => {
      'id': 'factory-spatial-a',
      'name': 'Factory Spatial A',
      'domainType': 'factory',
      'canvasSize': {'width': 100, 'depth': 60},
      'gridSize': 0.5,
      'updatedAt': '2026-12-18T10:00:00.000Z',
      'futureRootField': {'vendor': 'extension-x'},
      'elements': [
        {
          'id': 'zone-01',
          'typeId': 'factory.zone',
          'label': 'Zone 01',
          'position': {'x': 0, 'y': 0},
          'size': {'width': 30, 'depth': 20},
          'status': 'active',
          'futureZoneField': 'keep-zone',
        },
        {
          'id': 'machine-01',
          'typeId': 'factory.machine',
          'label': 'Machine 01',
          'position': {'x': 5, 'y': 8},
          'rotationDeg': 90,
          'pivotX': 0.25,
          'pivotY': 0.75,
          'size': {'width': 4, 'depth': 3},
          'parentId': 'zone-01',
          'status': 'available',
          'locked': true,
          'visible': false,
          'domainEntityId': 'machine-entity-01',
          'groupId': 'line-a',
          'kindVersion': 2,
          'properties': {'powerKw': 12},
          'futureElementField': {'vendor': 'extension-y'},
        },
      ],
    };

DigitStudioSpatialMigrationResult _migrate(
  Map<String, Object?> source,
) =>
    DigitStudioSpatialMigration.fromLegacy(
      legacy: DigitStudioDocumentAdapter.decode(source),
      coordinateFrame: DigitSpatialCoordinateFrame(
        id: 'factory-site-a',
        unit: 'm',
      ),
    );

void main() {
  group('DigitStudioSpatialMigration', () {
    test('lifts hierarchy and separates runtime status from design sidecar', () {
      final result = _migrate(_legacyFixture());
      final document = result.snapshot.document;
      final machine = document.nodeById('machine-01')!;

      expect(document.coordinateFrame.id, 'factory-site-a');
      expect(document.coordinateFrame.unit, 'm');
      expect(machine.parentId, 'zone-01');
      expect(machine.geometry.footprintWidth, 4);
      expect(machine.geometry.footprintDepth, 3);
      expect(machine.geometry.height, isNull);
      expect(machine.geometry.transform.rotation.z, closeTo(0.70710678, 1e-7));
      expect(machine.isLocked, isTrue);
      expect(machine.isVisible, isFalse);
      expect(machine.domainEntityId, 'machine-entity-01');
      expect(machine.groupId, 'line-a');
      expect(machine.properties, {'powerKw': 12});

      expect(result.runtimeStatusByNodeId, {
        'zone-01': 'active',
        'machine-01': 'available',
      });
      expect(
        result.snapshot.sidecar.rootMetadata['futureRootField'],
        {'vendor': 'extension-x'},
      );
      expect(
        result.snapshot.sidecar.nodeMetadata['machine-01'],
        {'futureElementField': {'vendor': 'extension-y'}},
      );
      expect(
        result.snapshot.sidecar.nodeMetadata['machine-01']!.containsKey('status'),
        isFalse,
      );
      expect(
        result.snapshot.sidecar.nodeMetadata['machine-01']!.containsKey('parentId'),
        isFalse,
      );
    });

    test('rejects dangling legacy parent references instead of repairing them', () {
      final source = _legacyFixture();
      final elements = source['elements'] as List;
      (elements[1] as Map)['parentId'] = 'missing-zone';

      expect(() => _migrate(source), throwsArgumentError);
    });

    test('rejects cyclic legacy hierarchy before exposing a snapshot', () {
      final source = _legacyFixture();
      final elements = source['elements'] as List;
      (elements[0] as Map)['parentId'] = 'machine-01';

      expect(() => _migrate(source), throwsArgumentError);
    });

    test('sidecar codec round-trips and binds to the spatial document ID', () {
      final snapshot = _migrate(_legacyFixture()).snapshot;
      final encoded = DigitStudioSpatialSidecarCodec.encode(snapshot);
      final decoded = DigitStudioSpatialSidecarCodec.decode(
        encoded,
        document: snapshot.document,
      );

      expect(decoded.sidecar.rootMetadata, snapshot.sidecar.rootMetadata);
      expect(decoded.sidecar.nodeMetadata, snapshot.sidecar.nodeMetadata);
      expect(
        () => DigitStudioSpatialSidecarCodec.decode(
          {...encoded, 'documentId': 'another-document'},
          document: snapshot.document,
        ),
        throwsArgumentError,
      );
      expect(
        () => DigitStudioSpatialSidecarCodec.decode(
          {...encoded, 'schemaVersion': 99},
          document: snapshot.document,
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('DigitStudioSpatialEditorSession', () {
    test('commits and restores spatial document plus sidecar atomically', () {
      final migrated = _migrate(_legacyFixture());
      final session = DigitStudioSpatialEditorSession.open(migrated.snapshot);
      final changedNode = DigitSpatialNode(
        id: 'machine-01',
        kind: 'factory.machine',
        parentId: null,
        kindVersion: 2,
        domainEntityId: 'machine-entity-01',
        name: 'Machine 01 moved',
        groupId: 'line-a',
        isLocked: true,
        isVisible: false,
        geometry: const DigitSpatialGeometry(
          footprintWidth: 4,
          footprintDepth: 3,
          transform: DigitSpatialTransform(
            translation: DigitVector3(15, 18, 0),
          ),
        ),
        properties: {'powerKw': 12},
      );
      final changedDocument = DigitSpatialDocument(
        id: session.document.id,
        coordinateFrame: session.document.coordinateFrame,
        nodes: [
          session.document.nodeById('zone-01')!,
          changedNode,
        ],
      );
      final changedSidecar = session.snapshot.sidecar.copyWith(
        rootMetadata: {
          ...session.snapshot.sidecar.rootMetadata,
          'studioNote': 'updated',
        },
      );

      session.commit(
        DigitStudioSpatialSnapshot(
          document: changedDocument,
          sidecar: changedSidecar,
        ),
        expectedRevision: 0,
      );
      expect(session.revision, 1);
      expect(session.document.nodeById('machine-01')!.parentId, isNull);
      expect(session.snapshot.sidecar.rootMetadata['studioNote'], 'updated');

      final undone = session.undo();
      expect(session.revision, 2);
      expect(undone.document.nodeById('machine-01')!.parentId, 'zone-01');
      expect(undone.sidecar.rootMetadata.containsKey('studioNote'), isFalse);

      final redone = session.redo();
      expect(session.revision, 3);
      expect(redone.document.nodeById('machine-01')!.parentId, isNull);
      expect(redone.sidecar.rootMetadata['studioNote'], 'updated');
    });

    test('rejects stale revisions and coordinate-frame replacement', () {
      final snapshot = _migrate(_legacyFixture()).snapshot;
      final session = DigitStudioSpatialEditorSession.open(snapshot);

      expect(
        () => session.commit(snapshot, expectedRevision: 1),
        throwsStateError,
      );
      final otherFrame = DigitSpatialDocument(
        id: snapshot.document.id,
        coordinateFrame: DigitSpatialCoordinateFrame(
          id: 'different-frame',
          unit: 'm',
        ),
        nodes: snapshot.document.nodes,
      );
      expect(
        () => session.commitDocument(otherFrame, expectedRevision: 0),
        throwsArgumentError,
      );
      expect(session.revision, 0);
      expect(session.canUndo, isFalse);
    });

    test('runtime status is not part of session snapshots or history', () {
      final migration = _migrate(_legacyFixture());
      final session = DigitStudioSpatialEditorSession.open(migration.snapshot);

      session.commitSidecar(
        session.snapshot.sidecar.copyWith(
          rootMetadata: {
            ...session.snapshot.sidecar.rootMetadata,
            'custom': true,
          },
        ),
        expectedRevision: 0,
      );
      expect(migration.runtimeStatusByNodeId['machine-01'], 'available');
      expect(
        session.snapshot.sidecar.nodeMetadata['machine-01']!.containsKey('status'),
        isFalse,
      );
      expect(
        DigitStudioSpatialSidecarCodec.encode(session.snapshot)['nodeMetadata'],
        isNot(contains('status')),
      );
    });
  });
}

import 'dart:async';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

DigitStudioSpatialSnapshot _snapshot({
  String id = 'spatial-persist-01',
  String name = 'Factory A',
}) {
  final document = DigitSpatialDocument(
    id: id,
    coordinateFrame: DigitSpatialCoordinateFrame(
      id: 'site-frame',
      unit: 'm',
    ),
    nodes: [
      DigitSpatialNode(
        id: 'zone-01',
        kind: 'factory.zone',
        geometry: const DigitSpatialGeometry(
          footprintWidth: 12,
          footprintDepth: 8,
        ),
      ),
    ],
  );
  return DigitStudioSpatialSnapshot(
    document: document,
    sidecar: DigitStudioSpatialSidecar(
      rootMetadata: {'name': name, 'domainType': 'factory'},
      nodeMetadata: {
        'zone-01': {'vendorExtension': {'code': 'Z-01'}},
      },
    ),
  );
}

final class _BlockingSpatialRepository implements SpatialLayoutRepository {
  final started = Completer<void>();
  final release = Completer<void>();
  Map<String, Object?>? stored;

  @override
  Future<Map<String, Object?>?> findSpatialJson(String id) async => stored;

  @override
  Future<void> saveSpatialJson(Map<String, Object?> document) async {
    stored = document;
    if (!started.isCompleted) started.complete();
    await release.future;
  }

  @override
  Future<void> deleteSpatial(String id) async {
    if (stored?['documentId'] == id) stored = null;
  }
}

void main() {
  group('DigitStudioSpatialPersistenceCoordinator', () {
    test('round-trips one versioned bundle without narrowing metadata', () async {
      final repository = InMemoryLayoutRepository();
      final session = DigitStudioSpatialEditorSession.open(_snapshot());
      final coordinator = DigitStudioSpatialPersistenceCoordinator(
        session: session,
        repository: repository,
      );

      expect(coordinator.isDirty, isTrue);
      expect(await coordinator.save(), isTrue);
      expect(coordinator.isDirty, isFalse);

      final other = DigitStudioSpatialPersistenceCoordinator(
        session: DigitStudioSpatialEditorSession.open(
          _snapshot(id: 'temporary'),
        ),
        repository: repository,
      );
      expect(await other.load('spatial-persist-01'), isTrue);
      expect(other.snapshot.document.id, 'spatial-persist-01');
      expect(other.snapshot.document.coordinateFrame.unit, 'm');
      expect(other.snapshot.sidecar.rootMetadata['name'], 'Factory A');
      expect(
        other.snapshot.sidecar.nodeMetadata['zone-01']!['vendorExtension'],
        {'code': 'Z-01'},
      );
      expect(other.isDirty, isFalse);
    });

    test('keeps spatial v2 storage separate from legacy v1 records', () async {
      final repository = InMemoryLayoutRepository();
      await repository.saveJson({
        'id': 'shared-id',
        'name': 'Legacy plan',
        'domainType': 'factory',
        'canvasSize': {'width': 20, 'depth': 20},
        'gridSize': 1,
        'elements': [],
      });
      final coordinator = DigitStudioSpatialPersistenceCoordinator(
        session: DigitStudioSpatialEditorSession.open(
          _snapshot(id: 'shared-id'),
        ),
        repository: repository,
      );

      expect(await coordinator.save(), isTrue);
      final legacy = await repository.findJson('shared-id');
      final spatial = await repository.findSpatialJson('shared-id');
      expect(legacy!['name'], 'Legacy plan');
      expect(spatial!['schema'], digitStudioSpatialBundleSchema);
      expect(
        (spatial['spatialDocument'] as Map)['schema'],
        spatialDocumentSchema,
      );
    });

    test('does not mark a newer session revision as saved by a late write',
        () async {
      final repository = _BlockingSpatialRepository();
      final coordinator = DigitStudioSpatialPersistenceCoordinator(
        session: DigitStudioSpatialEditorSession.open(_snapshot()),
        repository: repository,
      );

      final saving = coordinator.save();
      await repository.started.future;
      coordinator.session.commitSidecar(
        DigitStudioSpatialSidecar(
          rootMetadata: {'name': 'Edited while saving'},
        ),
        expectedRevision: 0,
      );
      repository.release.complete();

      expect(await saving, isFalse);
      expect(coordinator.isDirty, isTrue);
    });

    test('missing or malformed loads leave the active session unchanged',
        () async {
      final repository = InMemoryLayoutRepository();
      final coordinator = DigitStudioSpatialPersistenceCoordinator(
        session: DigitStudioSpatialEditorSession.open(_snapshot()),
        repository: repository,
      );
      final original = coordinator.snapshot;

      expect(await coordinator.load('missing'), isFalse);
      expect(identical(coordinator.snapshot, original), isTrue);

      await repository.saveSpatialJson({
        'schema': digitStudioSpatialBundleSchema,
        'schemaVersion': 99,
        'documentId': 'spatial-persist-01',
      });
      await expectLater(
        coordinator.load('spatial-persist-01'),
        throwsA(isA<UnsupportedError>()),
      );
      expect(identical(coordinator.snapshot, original), isTrue);
    });
  });
}

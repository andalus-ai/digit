import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture({
  String id = 'factory-a',
  String label = 'Machine 01',
}) =>
    {
      'id': id,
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
          'label': label,
          'position': {'x': 5, 'y': 8},
          'size': {'width': 4, 'depth': 3},
          'parentId': 'production-zone',
          'status': 'available',
          'futureElementField': 'keep-me',
        },
      ],
    };

void main() {
  group('DigitStudioPersistenceCoordinator', () {
    test('saves and reloads the full paired JSON payload', () async {
      final repository = InMemoryLayoutRepository();
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      final persistence = DigitStudioPersistenceCoordinator(
        host: host,
        repository: repository,
      );

      host.renameNode('machine-01', 'Machine 02');
      expect(host.isDirty, isTrue);
      expect(await persistence.save(), isTrue);
      expect(host.isDirty, isFalse);

      final stored = await repository.findJson('factory-a');
      expect(stored?['futureRootField'], {'vendor': 'extension-x'});
      final storedElement = (stored?['elements'] as List).single as Map;
      expect(storedElement['label'], 'Machine 02');
      expect(storedElement['status'], 'available');
      expect(storedElement['parentId'], 'production-zone');
      expect(storedElement['futureElementField'], 'keep-me');

      expect(await persistence.load('factory-b'), isFalse);
      expect(await repository.saveJson(_fixture(id: 'factory-b')), isA<void>());
      expect(await persistence.load('factory-b'), isTrue);
      expect(host.document.id, 'factory-b');
      expect(host.isDirty, isFalse);
      expect(host.exportJson()['futureRootField'], {'vendor': 'extension-x'});
    });

    test('serializes saves and loads in invocation order', () async {
      final repository = InMemoryLayoutRepository();
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      final persistence = DigitStudioPersistenceCoordinator(
        host: host,
        repository: repository,
      );

      final firstSave = persistence.save();
      host.renameNode('machine-01', 'Machine after queued save');
      final secondSave = persistence.save();

      expect(await firstSave, isFalse);
      expect(await secondSave, isTrue);
      final stored = await repository.findJson('factory-a');
      final element = (stored?['elements'] as List).single as Map;
      expect(element['label'], 'Machine after queued save');
      expect(host.isDirty, isFalse);

      final load = persistence.load('factory-a');
      host.renameNode('machine-01', 'Edit after load was queued');
      expect(await load, isTrue);
      expect(host.isDirty, isFalse);
      expect(host.exportJson()['elements'] is List, isTrue);
    });
  });
}

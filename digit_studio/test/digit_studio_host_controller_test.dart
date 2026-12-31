import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:digit_studio/studio/domain/generators/warehouse_rack_generator.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture({
  String id = 'factory-a',
  String label = 'Machine 01',
}) => {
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
  group('DigitStudioHostController', () {
    test('uses one paired session as the document and history source', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);

      final next = host.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 15,
            top: 18,
            width: 4,
            height: 3,
          ),
        ),
      });
      host.commit(next, expectedRevision: 0);

      expect(host.state.document.revision, 1);
      expect(host.state.canUndo, isTrue);
      expect(host.state.schema.element('machine-01')!.position.x, 15);
      expect(
        (host.state.snapshot.toStudioJson()['futureRootField'] as Map)['vendor'],
        'extension-x',
      );
    });

    test('hierarchy sidecar edits notify and share undo redo history', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      var notifications = 0;
      host.addListener(() => notifications++);

      host.setNodeParent('machine-01', null);
      expect(host.state.document.revision, 1);
      expect(host.state.canUndo, isTrue);
      expect(notifications, 1);
      expect(
        ((host.snapshot.toStudioJson()['elements'] as List).single as Map)
            .containsKey('parentId'),
        isFalse,
      );

      host.undo();
      expect(host.state.document.revision, 2);
      expect(
        ((host.snapshot.toStudioJson()['elements'] as List).single as Map)
            ['parentId'],
        'production-zone',
      );
      host.redo();
      expect(host.state.document.revision, 3);
      expect(
        ((host.snapshot.toStudioJson()['elements'] as List).single as Map)
            .containsKey('parentId'),
        isFalse,
      );
      expect(notifications, 3);
    });

    test(
      'exports the complete paired payload and tracks acknowledged saves',
      () {
        final host = DigitStudioHostController.openJson(_fixture());
        addTearDown(host.dispose);

        expect(host.isDirty, isFalse);
        final initialSave = host.captureSave();
        final initialPayload = initialSave.toJson();
        expect(initialPayload['futureRootField'], {'vendor': 'extension-x'});
        final initialElement =
            (initialPayload['elements'] as List).single as Map;
        expect(initialElement['status'], 'available');
        expect(initialElement['parentId'], 'production-zone');
        expect(initialElement['futureElementField'], 'keep-me');

        // Exported data is detached from the live paired snapshot.
        initialPayload['name'] = 'mutated outside the host';
        expect(host.exportJson()['name'], 'Factory A');

        host.renameNode('machine-01', 'Machine 02');
        expect(host.isDirty, isTrue);

        // A save that completes after a newer edit must not clear dirty state.
        expect(host.markSaved(initialSave), isFalse);
        expect(host.isDirty, isTrue);

        final savedSnapshot = host.captureSave();
        final savedPayload = savedSnapshot.toJson();
        final savedElement = (savedPayload['elements'] as List).single as Map;
        expect(savedElement['label'], 'Machine 02');
        expect(savedElement['status'], 'available');
        expect(savedElement['parentId'], 'production-zone');
        expect(host.markSaved(savedSnapshot), isTrue);
        expect(host.isDirty, isFalse);

        host.setNodeParent('machine-01', null);
        expect(host.isDirty, isTrue);
        final hierarchySnapshot = host.captureSave();
        final hierarchyPayload = hierarchySnapshot.toJson();
        final hierarchyElement =
            (hierarchyPayload['elements'] as List).single as Map;
        expect(hierarchyElement.containsKey('parentId'), isFalse);
        expect(host.markSaved(hierarchySnapshot), isTrue);
        expect(host.isDirty, isFalse);

        final staleBeforeSameIdentityReload = host.captureSave();
        host.replaceJson(_fixture(id: 'factory-a', label: 'Reloaded machine'));
        expect(host.isDirty, isFalse);
        expect(host.document.id, 'factory-a');
        expect(host.markSaved(staleBeforeSameIdentityReload), isFalse);

        host.renameNode('machine-01', 'Factory B machine');
        expect(host.isDirty, isTrue);
        host.replaceJson(_fixture(id: 'factory-b'));
        expect(host.isDirty, isFalse);
        expect(host.document.id, 'factory-b');
      },
    );

    test('selection and editor preferences do not create document history', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      var notifications = 0;
      host.addListener(() => notifications++);

      host.setSelection(['machine-01', 'missing-node']);
      host.setSnapToGrid(false);
      host.setMode(StudioMode.operate);

      expect(host.state.selectedNodeIds, {'machine-01'});
      expect(host.state.snapToGrid, isFalse);
      expect(host.state.mode, StudioMode.operate);
      expect(host.state.document.revision, 0);
      expect(host.state.canUndo, isFalse);
      expect(notifications, 3);
    });

    test('keyboard nudge moves selected unlocked nodes in one paired history entry', () {
      final source = _fixture();
      (source['elements'] as List).add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 12, 'y': 18},
        'size': {'width': 1, 'depth': 1},
        'locked': true,
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);
      host.setSelection(['machine-01', 'sensor-01']);

      host.moveSelectedNodes(deltaX: 0.5, deltaY: -1.0);

      expect(host.document.revision, 1);
      expect(host.document.nodeById('machine-01')!.geometry.position,
          const LayoutPoint(5.5, 7));
      expect(host.document.nodeById('sensor-01')!.geometry.position,
          const LayoutPoint(12, 18));
      expect(host.state.selectedNodeIds, {'machine-01', 'sensor-01'});
      expect(host.state.canUndo, isTrue);

      host.undo();
      expect(host.document.nodeById('machine-01')!.geometry.position,
          const LayoutPoint(5, 8));
      expect(host.document.nodeById('sensor-01')!.geometry.position,
          const LayoutPoint(12, 18));
    });

    test('undo and redo are routed through the paired session only', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      final moved = host.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 25,
            top: 28,
            width: 4,
            height: 3,
          ),
        ),
      });
      host.commit(moved, expectedRevision: 0);

      host.undo();
      expect(host.state.schema.element('machine-01')!.position.x, 5);
      expect(host.state.canRedo, isTrue);

      host.redo();
      expect(host.state.schema.element('machine-01')!.position.x, 25);
      expect(host.state.canUndo, isTrue);
    });

    test('document replacement is atomic and resets selection and history', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      final moved = host.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 12,
            top: 13,
            width: 4,
            height: 3,
          ),
        ),
      });
      host.commit(moved, expectedRevision: 0);
      host.setSelection(['machine-01']);

      expect(
        () => host.replaceJson({'id': 'invalid'}),
        throwsA(anything),
      );
      expect(host.state.document.id, 'factory-a');
      expect(host.state.selectedNodeIds, {'machine-01'});
      expect(host.state.canUndo, isTrue);

      host.replaceJson(_fixture(id: 'factory-b', label: 'Machine B'));
      expect(host.state.document.id, 'factory-b');
      expect(host.state.selectedNodeIds, isEmpty);
      expect(host.state.canUndo, isFalse);
      expect(host.state.schema.element('machine-01')!.label, 'Machine B');
    });

    test('stale commits do not notify or mutate the active document', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      var notifications = 0;
      host.addListener(() => notifications++);
      final stale = host.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 30,
            top: 38,
            width: 4,
            height: 3,
          ),
        ),
      });

      expect(
        () => host.commit(stale, expectedRevision: 9),
        throwsStateError,
      );
      expect(host.state.document.revision, 0);
      expect(host.state.canUndo, isFalse);
      expect(notifications, 0);
    });

    test('palette insertion and inspector edits use one host history', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      const type = ElementTypeDef(
        id: 'factory.sensor',
        label: 'Sensor',
        category: 'Equipment',
        shape: ElementShape.circle,
        defaultSize: Size2D(1, 1),
      );

      final id = host.addElement(type, const LayoutPoint(3.2, 4.1));
      expect(id, 'factory.sensor-0001');
      expect(host.state.document.revision, 1);
      expect(host.state.selectedNodeIds, {id});
      expect(host.state.schema.element(id)!.position.x, 3.0);
      expect(host.state.schema.element(id)!.position.y, 4.0);
      expect(host.state.canUndo, isTrue);

      host.renameNode(id, 'Temperature sensor');
      host.setNodeGeometry(
        id,
        const LayoutRect(left: 6, top: 7, width: 2, height: 1),
      );
      host.setNodeRotation(id, 45);
      host.setNodeLocked(id, true);

      expect(host.state.document.revision, 5);
      final node = host.state.document.nodeById(id)!;
      expect(node.name, 'Temperature sensor');
      expect(node.geometry, const LayoutRect(left: 6, top: 7, width: 2, height: 1));
      expect(node.transform.rotationDegrees, 45);
      expect(node.isLocked, isTrue);

      host.undo();
      expect(host.state.document.nodeById(id)!.isLocked, isFalse);
    });

    test('rejects palette and inspector mutations in operation mode', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      host.setMode(StudioMode.operate);
      const type = ElementTypeDef(
        id: 'factory.sensor',
        label: 'Sensor',
        category: 'Equipment',
        shape: ElementShape.circle,
        defaultSize: Size2D(1, 1),
      );

      expect(
        () => host.addElement(type, const LayoutPoint(1, 1)),
        throwsStateError,
      );
      expect(host.state.document.revision, 0);
      expect(host.state.canUndo, isFalse);
    });

    test('layers expose stable parent and depth projection', () {
      final source = _fixture();
      final elements = source['elements'] as List;
      elements[0]['parentId'] = 'assembly-zone';
      elements.add({
        'id': 'assembly-zone',
        'typeId': 'factory.zone',
        'label': 'Assembly zone',
        'position': {'x': 0, 'y': 0},
        'size': {'width': 30, 'depth': 20},
      });
      elements.add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 6, 'y': 8},
        'size': {'width': 1, 'depth': 1},
        'parentId': 'machine-01',
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      final layers = host.layerEntries;
      expect(layers.map((entry) => entry.id), [
        'machine-01',
        'assembly-zone',
        'sensor-01',
      ]);
      expect(layers.first.depth, 1);
      expect(layers.last.depth, 2);
      expect(layers.first.parentId, 'assembly-zone');
    });

    test('multi-node parent changes validate cycles and commit atomically', () {
      final source = _fixture();
      (source['elements'] as List).add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 6, 'y': 8},
        'size': {'width': 1, 'depth': 1},
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      expect(
        () => host.setNodeParents({
          'machine-01': 'sensor-01',
          'sensor-01': 'machine-01',
        }),
        throwsArgumentError,
      );
      expect(host.document.revision, 0);
      expect(host.state.canUndo, isFalse);

      host.setNodeParents({
        'machine-01': 'sensor-01',
        'sensor-01': null,
      });
      expect(host.document.revision, 1);
      final elements = host.snapshot.toStudioJson()['elements'] as List;
      final machine = elements.firstWhere((item) => item['id'] == 'machine-01') as Map;
      final sensor = elements.firstWhere((item) => item['id'] == 'sensor-01') as Map;
      expect(machine['parentId'], 'sensor-01');
      expect(sensor.containsKey('parentId'), isFalse);
      host.undo();
      expect(host.document.revision, 2);
    });

    test('groups and ungroups nodes through Core as one history operation', () {
      final source = _fixture();
      (source['elements'] as List).add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 6, 'y': 8},
        'size': {'width': 1, 'depth': 1},
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      final groupId = host.groupNodes(['machine-01', 'sensor-01']);
      expect(host.document.nodeById('machine-01')!.groupId, groupId);
      expect(host.document.nodeById('sensor-01')!.groupId, groupId);
      expect(host.document.revision, 1);

      host.ungroupNodes(['machine-01']);
      expect(host.document.nodeById('machine-01')!.groupId, isNull);
      expect(host.document.nodeById('sensor-01')!.groupId, isNull);
      expect(host.document.revision, 2);
      host.undo();
      expect(host.document.nodeById('machine-01')!.groupId, groupId);
    });

    test('duplicates selected hierarchy with remapped parents and no live status', () {
      final source = _fixture();
      final elements = source['elements'] as List;
      elements[0]['parentId'] = 'assembly-zone';
      elements.add({
        'id': 'assembly-zone',
        'typeId': 'factory.zone',
        'label': 'Assembly zone',
        'position': {'x': 0, 'y': 0},
        'size': {'width': 30, 'depth': 20},
      });
      elements.add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 6, 'y': 8},
        'size': {'width': 1, 'depth': 1},
        'parentId': 'machine-01',
        'status': 'online',
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      final copies = host.duplicateNodes(['machine-01', 'sensor-01']);
      expect(copies, hasLength(2));
      final jsonElements = host.snapshot.toStudioJson()['elements'] as List;
      final copiedMachine = jsonElements.firstWhere((item) => item['id'] == copies[0]) as Map;
      final copiedSensor = jsonElements.firstWhere((item) => item['id'] == copies[1]) as Map;
      expect(copiedMachine['parentId'], 'assembly-zone');
      expect(copiedSensor['parentId'], copies[0]);
      expect(copiedSensor.containsKey('status'), isFalse);
      expect(host.document.nodeById(copies[0])!.domainEntityId, isNull);
      expect(host.state.selectedNodeIds, copies.toSet());

      host.undo();
      expect(host.document.nodeById(copies[0]), isNull);
      host.redo();
      expect(host.document.nodeById(copies[0]), isNotNull);
    });

    test('cascade deletion removes hierarchy descendants in one transaction', () {
      final source = _fixture();
      final elements = source['elements'] as List;
      elements.add({
        'id': 'sensor-01',
        'typeId': 'factory.sensor',
        'label': 'Sensor 01',
        'position': {'x': 6, 'y': 8},
        'size': {'width': 1, 'depth': 1},
        'parentId': 'machine-01',
      });
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      host.removeNodesCascade(['machine-01']);
      expect(host.document.nodes.map((node) => node.id), isEmpty);
      expect(host.document.revision, 1);
      host.undo();
      expect(host.document.nodes.map((node) => node.id), ['machine-01', 'sensor-01']);
    });

    test('reorder and generator batches each create one undo step', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      const sensor = ElementTypeDef(
        id: 'factory.sensor',
        label: 'Sensor',
        category: 'Equipment',
        shape: ElementShape.circle,
        defaultSize: Size2D(1, 1),
      );
      const camera = ElementTypeDef(
        id: 'factory.camera',
        label: 'Camera',
        category: 'Equipment',
        shape: ElementShape.circle,
        defaultSize: Size2D(2, 2),
      );

      final ids = host.addElements(const [
        DigitStudioElementPlacement(type: sensor, position: LayoutPoint(2, 2)),
        DigitStudioElementPlacement(type: camera, position: LayoutPoint(4, 4)),
      ]);
      expect(ids, hasLength(2));
      expect(host.document.revision, 2);
      expect(host.state.canUndo, isTrue);
      host.undo();
      expect(host.document.nodes.map((node) => node.id), ['machine-01']);

      host.redo();
      host.reorderNodes([ids[1], 'machine-01', ids[0]]);
      expect(host.document.nodes.map((node) => node.id), [
        ids[1],
        'machine-01',
        ids[0],
      ]);
      host.undo();
      expect(host.document.nodes.map((node) => node.id), [
        'machine-01',
        ids[0],
        ids[1],
      ]);
    });

    test('generated domain layout replaces nodes and sidecar in one undo step', () {
      final source = _fixture();
      source['domainType'] = 'warehouse';
      source['canvasSize'] = {'width': 100, 'depth': 60};
      source['elements'] = [
        {
          'id': 'rack-001',
          'typeId': 'rack',
          'label': 'Old rack',
          'position': {'x': 1, 'y': 1},
          'size': {'width': 4, 'depth': 1},
          'status': 'occupied',
          'domainEntityId': 'warehouse-rack-entity',
          'futureElementField': 'must-not-leak',
        },
      ];
      final host = DigitStudioHostController.openJson(source);
      addTearDown(host.dispose);

      final generated = const WarehouseRackGenerator().generate(
        host.state.schema,
        {
          'rows': 1,
          'racksPerRow': 2,
          'baysPerRack': 3,
          'aisleWidth': 2,
          'rackDepth': 1,
        },
      );
      host.applyGeneratedSchema(generated);

      expect(host.document.revision, 1);
      expect(host.document.nodes, hasLength(8));
      expect(host.state.canUndo, isTrue);
      final json = host.snapshot.toStudioJson();
      expect(json['canvasSize'], {'width': generated.canvasSize.width, 'depth': generated.canvasSize.depth});
      expect(json['futureRootField'], {'vendor': 'extension-x'});
      final elements = json['elements'] as List;
      final rack = elements.firstWhere((item) => item['typeId'] == 'rack') as Map;
      final bay = elements.firstWhere((item) => item['typeId'] == 'bay') as Map;
      expect(bay['parentId'], rack['id']);
      expect(rack.containsKey('status'), isFalse);
      expect(rack.containsKey('domainEntityId'), isFalse);
      expect(rack.containsKey('futureElementField'), isFalse);
      expect(elements.any((item) => item['id'] == 'machine-01'), isFalse);

      host.undo();
      expect(host.document.revision, 2);
      expect(host.document.nodes.map((node) => node.id), ['rack-001']);
      expect(host.snapshot.toStudioJson()['canvasSize'], {'width': 100, 'depth': 60});
      host.redo();
      expect(host.document.nodes, hasLength(8));
      expect(host.document.revision, 3);
    });

    test('prunes selection when a committed document removes a node', () {
      final host = DigitStudioHostController.openJson(_fixture());
      addTearDown(host.dispose);
      host.setSelection(['machine-01']);
      final removed = host.document.removeNodes({'machine-01'});

      host.commit(removed, expectedRevision: 0);
      expect(host.state.selectedNodeIds, isEmpty);
    });
  });
}

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitStudioDocumentAdapter', () {
    test('preserves Studio metadata, hierarchy and unknown JSON fields', () {
      final source = <String, Object?>{
        'id': 'warehouse-a',
        'name': 'Warehouse A',
        'domainType': 'warehouse',
        'canvasSize': {'width': 80, 'depth': 40},
        'gridSize': 0.5,
        'updatedAt': '2026-12-18T10:00:00.000Z',
        'futureRootField': {'vendor': 'extension-x'},
        'elements': [
          {
            'id': 'rack-01',
            'typeId': 'warehouse.rack',
            'label': 'Rack 01',
            'position': {'x': 4, 'y': 8},
            'rotationDeg': 90,
            'size': {'width': 10, 'depth': 1.2},
            'parentId': 'zone-01',
            'status': 'occupied',
            'locked': true,
            'visible': false,
            'domainEntityId': 'warehouse-rack-entity-01',
            'groupId': 'rack-row-a',
            'kindVersion': 2,
            'properties': {
              'capacity': 24,
              'extension': {'aisle': 'A'},
            },
            'futureElementField': ['kept', 42],
          },
        ],
      };

      final snapshot = DigitStudioDocumentAdapter.decode(source);
      final node = snapshot.document.nodes.single;

      expect(node.id, 'rack-01');
      expect(node.kind, 'warehouse.rack');
      expect(node.geometry.left, 4);
      expect(node.geometry.top, 8);
      expect(node.geometry.width, 10);
      expect(node.geometry.height, 1.2);
      expect(node.transform.rotationDegrees, 90);
      expect(node.isLocked, isTrue);
      expect(node.isVisible, isFalse);
      expect(node.domainEntityId, 'warehouse-rack-entity-01');
      expect(node.groupId, 'rack-row-a');
      expect(node.kindVersion, 2);
      expect(node.properties['capacity'], 24);

      final encoded = DigitStudioDocumentAdapter.encode(snapshot);
      final element = (encoded['elements'] as List).single as Map;
      expect(encoded['domainType'], 'warehouse');
      expect(encoded['canvasSize'], {'width': 80, 'depth': 40});
      expect(encoded['gridSize'], 0.5);
      expect(encoded['futureRootField'], {'vendor': 'extension-x'});
      expect(element['parentId'], 'zone-01');
      expect(element['status'], 'occupied');
      expect(element['visible'], isFalse);
      expect(element['domainEntityId'], 'warehouse-rack-entity-01');
      expect(element['groupId'], 'rack-row-a');
      expect(element['kindVersion'], 2);
      expect(element['futureElementField'], ['kept', 42]);
      expect(element['properties'], {
        'capacity': 24,
        'extension': {'aisle': 'A'},
      });
    });

    test('retains sidecar metadata when Core geometry is edited', () {
      final snapshot = DigitStudioDocumentAdapter.decode({
        'id': 'parking-a',
        'name': 'Parking A',
        'domainType': 'parking',
        'canvasSize': {'width': 50, 'depth': 30},
        'gridSize': 1,
        'updatedAt': '2026-12-18T10:00:00.000Z',
        'elements': [
          {
            'id': 'spot-01',
            'typeId': 'parking.spot',
            'label': 'P-01',
            'position': {'x': 2, 'y': 3},
            'size': {'width': 2.5, 'depth': 5},
            'parentId': 'zone-east',
            'status': 'reserved',
            'locked': false,
            'properties': {'accessible': true},
          },
        ],
      });

      final changed = snapshot.document.transformNodes({
        'spot-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 12,
            top: 13,
            width: 2.5,
            height: 5,
          ),
        ),
      });
      final encoded = DigitStudioDocumentAdapter.encode(
        snapshot.withDocument(changed),
      );
      final element = (encoded['elements'] as List).single as Map;

      expect((element['position'] as Map)['x'], 12);
      expect((element['position'] as Map)['y'], 13);
      expect(element['parentId'], 'zone-east');
      expect(element['status'], 'reserved');
      expect(element.containsKey('rotationDeg'), isFalse);
      expect(element.containsKey('pivotX'), isFalse);
      expect(element.containsKey('pivotY'), isFalse);
      expect(element.containsKey('visible'), isFalse);
      expect(element['properties'], {'accessible': true});
    });

    test('preserves an empty Studio layout without fabricating Core nodes', () {
      final snapshot = DigitStudioDocumentAdapter.decode({
        'id': 'empty-layout',
        'name': 'Empty',
        'domainType': 'factory',
        'canvasSize': {'width': 100, 'depth': 60},
        'gridSize': 0.25,
        'updatedAt': '2026-12-18T10:00:00.000Z',
        'futureRootField': 'still-here',
        'elements': [],
      });

      expect(snapshot.document.nodes, isEmpty);
      expect(
        DigitStudioDocumentAdapter.encode(snapshot)['futureRootField'],
        'still-here',
      );
    });
  });
}

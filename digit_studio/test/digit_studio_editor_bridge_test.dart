import 'package:alhambra_digit_core/digit_core.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitStudioEditorBridge', () {
    test('opens a Studio schema as a shared Core editor document', () {
      final schema = LayoutSchema.fromJson({
        'id': 'factory-a',
        'name': 'Factory A',
        'domainType': 'factory',
        'canvasSize': {'width': 100, 'depth': 60},
        'gridSize': 0.5,
        'updatedAt': '2026-12-18T10:00:00.000Z',
        'elements': [
          {
            'id': 'machine-01',
            'typeId': 'factory.machine',
            'label': 'Machine 01',
            'position': {'x': 5, 'y': 8},
            'size': {'width': 4, 'depth': 3},
            'status': 'available',
            'parentId': 'production-zone',
          },
        ],
      });

      final snapshot = DigitStudioEditorBridge.open(schema);

      expect(snapshot.document.nodes.single.id, 'machine-01');
      expect(snapshot.document.nodes.single.kind, 'factory.machine');
      expect(snapshot.document.nodes.single.geometry.left, 5);
    });

    test('lossless JSON entry point retains unknown fields through edits', () {
      final snapshot = DigitStudioEditorBridge.openJson({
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
            'futureElementField': 'preserve-element',
          },
        ],
      });
      final changed = snapshot.document.transformNodes({
        'machine-01': LayoutNodeTransformPatch(
          geometry: const LayoutRect(
            left: 15,
            top: 18,
            width: 4,
            height: 3,
          ),
        ),
      });

      final result = DigitStudioEditorBridge.applyChange(
        snapshot: snapshot,
        document: changed,
      );
      final json = DigitStudioDocumentAdapter.encode(result.snapshot);
      final element = (json['elements'] as List).single as Map;

      expect(json['futureRootField'], {'vendor': 'extension-x'});
      expect(element['futureElementField'], 'preserve-element');
      expect((element['position'] as Map)['x'], 15);
    });

    test('applies Core geometry edits without losing modeled Studio data', () {
      final schema = LayoutSchema.fromJson({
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
            'parentId': 'east-zone',
            'status': 'reserved',
          },
        ],
      });
      final snapshot = DigitStudioEditorBridge.open(schema);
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

      final result = DigitStudioEditorBridge.applyChange(
        snapshot: snapshot,
        document: changed,
      );

      expect(result.schema.element('spot-01')!.position.x, 12);
      expect(result.schema.element('spot-01')!.position.y, 13);
      expect(result.schema.element('spot-01')!.parentId, 'east-zone');
      expect(result.schema.element('spot-01')!.status.name, 'reserved');
      expect(result.schema.domainType, 'parking');
    });

    test('rejects a changed document identity', () {
      final snapshot = DigitStudioEditorBridge.open(
        LayoutSchema.fromJson({
          'id': 'layout-a',
          'name': 'A',
          'domainType': 'warehouse',
          'canvasSize': {'width': 10, 'depth': 10},
          'gridSize': 1,
          'updatedAt': '2026-12-18T10:00:00.000Z',
          'elements': [],
        }),
      );
      final changedIdentity = LayoutDocument(id: 'layout-b', nodes: const []);

      expect(
        () => DigitStudioEditorBridge.applyChange(
          snapshot: snapshot,
          document: changedIdentity,
        ),
        throwsArgumentError,
      );
    });
  });
}

import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Digit Studio domain presets', () {
    test('includes the first and planned reusable domains', () {
      final ids = DomainPresets.all.map((preset) => preset.id).toSet();

      expect(
        ids,
        containsAll([
          'restaurant',
          'warehouse',
          'parking',
          'office',
          'port_terminal',
        ]),
      );
    });
  });

  group('LayoutSchema serialization', () {
    test('round-trips stable element identity and domain properties', () {
      final schema = LayoutSchema(
        id: 'layout-test',
        name: 'Warehouse A',
        domainType: 'warehouse',
        canvasSize: const Size2D(60, 40),
        gridSize: 1,
        updatedAt: DateTime.utc(2026, 12, 18),
        elements: const [
          LayoutElement(
            id: 'rack-01',
            typeId: 'rack',
            label: 'Rack 01',
            position: Point2D(4, 8),
            size: Size2D(10, 1.2),
            properties: {'capacity': 24},
          ),
        ],
      );

      final decoded = LayoutSchema.fromJson(schema.toJson());

      expect(decoded.id, schema.id);
      expect(decoded.domainType, 'warehouse');
      expect(decoded.elements.single.id, 'rack-01');
      expect(decoded.elements.single.properties['capacity'], 24);
    });
  });

  group('LayoutBackendConfig', () {
    test('normalizes the base URL path for relative resource resolution', () {
      final config = LayoutBackendConfig(
        baseUrl: Uri.parse('https://example.test/api/layouts'),
      );

      expect(config.baseUrl.toString(), 'https://example.test/api/layouts/');
      expect(
        config.baseUrl.resolve('layout-1').toString(),
        'https://example.test/api/layouts/layout-1',
      );
    });

    test('rejects non-http schemes', () {
      expect(
        () => LayoutBackendConfig(baseUrl: Uri.parse('file:///tmp/layouts')),
        throwsArgumentError,
      );
    });
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  final fixture = jsonDecode(
    File('test/fixtures/legacy_pos_digit_v1.json').readAsStringSync(),
  ) as Map<String, Object?>;

  group('LegacyLayoutView', () {
    test('projects metadata and geometry without changing the source payload',
        () {
      final document = LegacyLayoutCodec.decode(fixture);
      final before = document.toJson();
      final view = LegacyLayoutView.fromDocument(document);

      expect(view.id, 'layout-m4-pos-characterization');
      expect(view.name, 'POS characterization layout');
      expect(view.components, hasLength(1));
      expect(
        view.components.single.geometry,
        const LayoutRect(left: 24, top: 32, width: 180, height: 48),
      );
      expect(view.components.single.kindKey, 'text_label');
      expect(view.components.single.isVisible, isTrue);
      expect(document.toJson(), before);
    });

    test('does not invent geometry defaults for missing fields', () {
      final document = LegacyLayoutCodec.decode({
        'id': 'layout-no-geometry',
        'components': [
          {'id': 'node-1', 'type': 'vendor.shape.v2', 'x': 12, 'y': 8}
        ],
      });
      final view = LegacyLayoutView.fromDocument(document);

      expect(view.components.single.geometry, isNull);
      expect(
        view.components.single.diagnostics
            .where((item) => item.code == 'missing_geometry_field'),
        hasLength(2),
      );
      expect(view.components.single.kindKey, 'vendor.shape.v2');
      expect(jsonDecode(LegacyLayoutCodec.encode(document))['components'][0],
          containsPair('type', 'vendor.shape.v2'));
    });

    test('preserves malformed geometry and reports it', () {
      final document = LegacyLayoutCodec.decode({
        'components': [
          {
            'type': 42,
            'x': 'left',
            'y': 0,
            'width': -10,
            'height': 20,
            'extension': {'keep': true}
          }
        ],
      });
      final view = LegacyLayoutView.fromDocument(document);
      final component = view.components.single;

      expect(component.geometry, isNull);
      expect(component.kindKey, isNull);
      expect(component.rawKindValue, 42);
      expect(component.rawData['extension'], {'keep': true});
      expect(component.diagnostics.map((item) => item.code),
          containsAll(['invalid_geometry_field', 'invalid_geometry']));
    });

    test('reports malformed component entries without dropping source data',
        () {
      final document = LegacyLayoutCodec.decode({
        'components': [null, 'not-an-object', {'id': 'valid'}],
      });
      final view = LegacyLayoutView.fromDocument(document);

      expect(view.components, hasLength(1));
      expect(
        view.diagnostics.where((item) => item.code == 'invalid_component'),
        hasLength(2),
      );
      expect(jsonDecode(LegacyLayoutCodec.encode(document))['components'],
          hasLength(3));
    });

    test('raw data returned by a component is a defensive deep copy', () {
      final document = LegacyLayoutCodec.decode({
        'components': [
          {'id': 'node-1', 'type': 'custom', 'nested': {'value': 1}}
        ],
      });
      final component =
          LegacyLayoutView.fromDocument(document).components.single;
      final copy = component.rawData;
      (copy['nested'] as Map)['value'] = 2;

      expect(component.rawData['nested'], {'value': 1});
    });
  });
}

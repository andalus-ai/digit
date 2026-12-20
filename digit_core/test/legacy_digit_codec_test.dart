import 'dart:convert';
import 'dart:io';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  final fixture = jsonDecode(
    File('test/fixtures/legacy_pos_digit_v1.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('LegacyLayoutCodec', () {
    test('round-trips the legacy raw layout fixture without field loss', () {
      final document = LegacyLayoutCodec.decode(fixture);
      final encoded = LegacyLayoutCodec.encode(document);
      expect(jsonDecode(encoded), fixture);
      expect(document.isExportPackage, isFalse);
      expect(document.componentTypeKeys, ['text_label']);
    });

    test('preserves unknown component kinds and opaque nested properties', () {
      final input = <String, Object?>{
        'id': 'layout-unknown-kind',
        'components': [
          {
            'id': 'node-1',
            'type': 'vendor.custom_widget.v7',
            'x': 10,
            'y': 20,
            'width': 30,
            'height': 40,
            'vendorPayload': {
              'futureFlag': true,
              'nested': [1, 'two', null],
            },
          },
        ],
        'futureLayoutField': {'keep': 'me'},
      };

      final document = LegacyLayoutCodec.decode(input);
      expect(document.componentTypeKeys, ['vendor.custom_widget.v7']);
      expect(jsonDecode(LegacyLayoutCodec.encode(document)), input);
    });

    test('preserves export wrapper metadata and unknown root fields', () {
      final input = <String, Object?>{
        'schema': legacyLayoutExportSchema,
        'schemaVersion': legacyLayoutExportSchemaVersion,
        'exportedAt': '2026-12-15T00:00:00.000Z',
        'summary': {'components': {'total': 1}},
        'layout': fixture,
        'vendorMetadata': {'origin': 'extension-x'},
      };

      final document = LegacyLayoutCodec.decode(input);
      expect(document.isExportPackage, isTrue);
      expect(document.schemaVersion, legacyLayoutExportSchemaVersion);
      expect(document.layoutData, fixture);
      expect(jsonDecode(LegacyLayoutCodec.encode(document)), input);
    });

    test('returns defensive copies', () {
      final document = LegacyLayoutCodec.decode(fixture);
      final copy = document.toJson();
      (copy['components'] as List).clear();

      expect(document.components, hasLength(1));
      expect(fixture['components'], hasLength(1));
    });

    test('rejects malformed JSON roots and known unsupported export versions',
        () {
      expect(
        () => LegacyLayoutCodec.decodeString('[]'),
        throwsFormatException,
      );
      expect(
        () => LegacyLayoutCodec.decode({
          'schema': legacyLayoutExportSchema,
          'schemaVersion': 2,
          'layout': fixture,
        }),
        throwsUnsupportedError,
      );
    });

    test('rejects known export packages without a layout object', () {
      expect(
        () => LegacyLayoutCodec.decode({
          'schema': legacyLayoutExportSchema,
          'schemaVersion': legacyLayoutExportSchemaVersion,
          'layout': null,
        }),
        throwsFormatException,
      );
    });
  });
}

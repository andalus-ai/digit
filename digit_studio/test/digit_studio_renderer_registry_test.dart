import 'dart:ui' as ui;

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitStudioRendererRegistry', () {
    test('registers every asset kind declared by a domain preset', () {
      final registry =
          DigitStudioRendererRegistry.forPreset(DomainPresets.restaurant);

      expect(registry.kinds, containsAll([
        'zone',
        'wall',
        'door',
        'table_2',
        'table_4',
        'table_6',
        'chair',
        'bar_counter',
      ]));
    });

    test('keeps domain kinds scoped to the selected preset', () {
      final registry =
          DigitStudioRendererRegistry.forPreset(DomainPresets.parking);

      expect(registry.rendererFor('parking_spot'), isNotNull);
      expect(registry.rendererFor('table_4'), isNull);
    });

    test('paints a typed node and its label without runtime status input', () {
      final registry =
          DigitStudioRendererRegistry.forPreset(DomainPresets.restaurant);
      final renderer = registry.rendererFor('table_2')!;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      renderer.paint(
        canvas,
        const Rect.fromLTWH(0, 0, 40, 40),
        LayoutNode(
          id: 'table-01',
          kind: 'table_2',
          name: 'T-01',
          geometry: const LayoutRect(
            left: 0,
            top: 0,
            width: 40,
            height: 40,
          ),
        ),
        true,
        1,
      );

      recorder.endRecording();
    });

    test('allows host-level color overrides without mutating domain presets', () {
      final registry = DigitStudioRendererRegistry.forPreset(
        DomainPresets.warehouse,
        colorOverrides: const {'rack': Color(0xFF123456)},
      );

      expect(registry.rendererFor('rack'), isNotNull);
      expect(DomainPresets.warehouse.typeById('rack'), isNotNull);
    });
  });
}

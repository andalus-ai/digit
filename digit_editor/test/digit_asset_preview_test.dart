import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeResolver implements LayoutAssetPreviewResolver {
  _FakeResolver(this.provider);

  final ImageProvider<Object>? provider;
  Object? error;
  int calls = 0;
  String? lastVariantId;

  @override
  Future<ImageProvider<Object>?> resolve(
    LayoutAssetVersionRef reference, {
    required String variantId,
  }) async {
    calls++;
    lastVariantId = variantId;
    if (error != null) throw error!;
    return provider;
  }
}

void main() {
  const reference = LayoutAssetVersionRef(assetId: 'chair', version: 2);

  testWidgets('shows resolved preview and uses requested variant', (
    tester,
  ) async {
    final resolver = _FakeResolver(
      MemoryImage(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/pWQAAAAASUVORK5CYII=',
      )),
    );
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 120,
        height: 100,
        child: LayoutAssetPreview(
          reference: reference,
          resolver: resolver,
          variantId: 'thumbnail',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(resolver.calls, 1);
    expect(resolver.lastVariantId, 'thumbnail');
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('shows error state when resolver returns no rendition', (
    tester,
  ) async {
    final resolver = _FakeResolver(null);
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 120,
        height: 100,
        child: LayoutAssetPreview(
          reference: reference,
          resolver: resolver,
          errorBuilder: (_) => const Text('Preview unavailable'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Preview unavailable'), findsOneWidget);
  });

  testWidgets('re-resolves when immutable asset version changes', (
    tester,
  ) async {
    final resolver = _FakeResolver(null);
    Widget build(int version) => MaterialApp(
          home: SizedBox(
            width: 120,
            height: 100,
            child: LayoutAssetPreview(
              reference: LayoutAssetVersionRef(
                assetId: 'chair',
                version: version,
              ),
              resolver: resolver,
            ),
          ),
        );
    await tester.pumpWidget(build(1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(2));
    await tester.pumpAndSettle();
    expect(resolver.calls, 2);
  });

  test('caching resolver deduplicates and invalidates versioned lookups', () async {
    final delegate = _FakeResolver(MemoryImage(Uint8List(0)));
    final cache = CachingLayoutAssetPreviewResolver(delegate, maxEntries: 2);
    await cache.resolve(reference, variantId: 'thumbnail');
    await cache.resolve(reference, variantId: 'thumbnail');
    expect(delegate.calls, 1);
    expect(cache.length, 1);
    cache.invalidate(reference);
    expect(cache.length, 0);
    await cache.resolve(reference, variantId: 'thumbnail');
    expect(delegate.calls, 2);
  });

  test('cache does not retain missing or failed resolutions', () async {
    final delegate = _FakeResolver(null);
    final cache = CachingLayoutAssetPreviewResolver(delegate);
    await cache.resolve(reference, variantId: 'thumbnail');
    expect(cache.length, 0);
    delegate.error = StateError('temporary resolver failure');
    await expectLater(
      cache.resolve(reference, variantId: 'thumbnail'),
      throwsA(isA<StateError>()),
    );
    expect(cache.length, 0);
    delegate.error = null;
    await cache.resolve(reference, variantId: 'thumbnail');
    expect(delegate.calls, 3);
  });

  test('cache is bounded and variants are distinct cache keys', () async {
    final delegate = _FakeResolver(null);
    final cache = CachingLayoutAssetPreviewResolver(delegate, maxEntries: 2);
    await cache.resolve(reference, variantId: 'thumbnail');
    await cache.resolve(reference, variantId: 'editor-preview');
    await cache.resolve(
      const LayoutAssetVersionRef(assetId: 'table', version: 1),
      variantId: 'thumbnail',
    );
    expect(cache.length, 2);
    expect(delegate.calls, 3);
  });
}

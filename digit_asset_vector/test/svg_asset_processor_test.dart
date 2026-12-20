import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_digit_asset_processing/digit_asset_processing.dart';
import 'package:alhambra_digit_asset_vector/digit_asset_vector.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

const source = LayoutAssetVersionRef(assetId: 'shape-library', version: 5);
const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

const safeSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 80">
  <defs><linearGradient id="paint"><stop offset="0" stop-color="#fff"/></linearGradient></defs>
  <rect x="2" y="3" width="90" height="70" fill="url(#paint)"/>
</svg>
''';

LayoutAssetProcessingProfile profile() => const LayoutAssetProcessingProfile(
  id: 'svg-safe-v1',
  version: 1,
  purposes: {LayoutAssetProcessingPurpose.sanitizedVector},
  maxOutputBytes: 1024 * 1024,
  maxDimension: 2048,
);

void main() {
  test('sanitizes allow-listed SVG and publishes exact-version rendition', () async {
    List<LayoutVectorRenditionPayload>? published;
    final processor = LayoutSvgAssetProcessor(
      readSource: (_) async => Uint8List.fromList(utf8.encode(safeSvg)),
      publishRenditions: (items) async => published = items,
      sha256: (_) async => digest,
      createRenditionId: () => 'svg-clean-1',
      clock: () => DateTime.utc(2026),
    );
    final outputs = await processor.process(
      source: source,
      profile: profile(),
      isCancellationRequested: () => false,
    );
    expect(outputs, hasLength(1));
    expect(outputs.single.source.version, 5);
    expect(outputs.single.mimeType, 'image/svg+xml');
    expect(published, hasLength(1));
    final sanitized = utf8.decode(published!.single.bytes);
    expect(sanitized, contains('xmlns="http://www.w3.org/2000/svg"'));
    expect(sanitized, contains('url(#paint)'));
    expect(sanitized, isNot(contains('<!DOCTYPE')));
  });

  test('rejects scripts, event handlers, foreign content and external references', () async {
    final malicious = [
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><script>alert(1)</script></svg>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect onload="alert(1)" width="2" height="2"/></svg>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><foreignObject/></svg>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect fill="url(https://evil.test/x)"/></svg>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><image href="https://evil.test/x"/></svg>',
    ];
    for (final value in malicious) {
      final processor = LayoutSvgAssetProcessor(
        readSource: (_) async => Uint8List.fromList(utf8.encode(value)),
        publishRenditions: (_) async {},
        sha256: (_) async => digest,
        createRenditionId: () => 'blocked',
      );
      await expectLater(processor.process(
        source: source, profile: profile(),
        isCancellationRequested: () => false,
      ), throwsFormatException);
    }
  });

  test('rejects DTD/entity declarations, unknown local references and invalid viewBox', () async {
    final invalid = [
      '<!DOCTYPE svg [<!ENTITY x "boom">]><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"/>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect fill="url(#missing)"/></svg>',
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 -1 10"/>',
    ];
    for (final value in invalid) {
      final processor = LayoutSvgAssetProcessor(
        readSource: (_) async => Uint8List.fromList(utf8.encode(value)),
        publishRenditions: (_) async {},
        sha256: (_) async => digest,
        createRenditionId: () => 'invalid',
      );
      await expectLater(processor.process(
        source: source, profile: profile(),
        isCancellationRequested: () => false,
      ), throwsFormatException);
    }
  });

  test('enforces byte, element and depth limits', () async {
    final bytes = Uint8List.fromList(utf8.encode(safeSvg));
    final limited = LayoutSvgAssetProcessor(
      readSource: (_) async => bytes,
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'limited',
      limits: const LayoutSvgSanitizationLimits(maxSourceBytes: 8),
    );
    await expectLater(limited.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);

    final tooMany = LayoutSvgAssetProcessor(
      readSource: (_) async => bytes,
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'too-many',
      limits: const LayoutSvgSanitizationLimits(maxElements: 1),
    );
    await expectLater(tooMany.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);
  });

  test('cancellation and invalid digest prevent publication', () async {
    var writes = 0;
    final cancelled = LayoutSvgAssetProcessor(
      readSource: (_) async => Uint8List.fromList(utf8.encode(safeSvg)),
      publishRenditions: (_) async => writes++,
      sha256: (_) async => digest,
      createRenditionId: () => 'cancelled',
    );
    expect(await cancelled.process(
      source: source, profile: profile(),
      isCancellationRequested: () => true,
    ), isEmpty);
    expect(writes, 0);

    final badDigest = LayoutSvgAssetProcessor(
      readSource: (_) async => Uint8List.fromList(utf8.encode(safeSvg)),
      publishRenditions: (_) async => writes++,
      sha256: (_) async => 'bad',
      createRenditionId: () => 'bad-digest',
    );
    await expectLater(badDigest.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
    expect(writes, 0);
  });

  test('rejects profiles that do not request sanitized vectors', () async {
    final processor = LayoutSvgAssetProcessor(
      readSource: (_) async => Uint8List.fromList(utf8.encode(safeSvg)),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
    );
    await expectLater(processor.process(
      source: source,
      profile: const LayoutAssetProcessingProfile(
        id: 'raster-only', version: 1,
        purposes: {LayoutAssetProcessingPurpose.thumbnail},
      ),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
  });
}

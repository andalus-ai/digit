import 'dart:typed_data';

import 'package:alhambra_digit_asset_processing/digit_asset_processing.dart';
import 'package:alhambra_digit_asset_raster/digit_asset_raster.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

const source = LayoutAssetVersionRef(assetId: 'background', version: 2);
const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

Uint8List pngBytes({int width = 640, int height = 320}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(200, 100, 50));
  return Uint8List.fromList(img.encodePng(image));
}

LayoutAssetProcessingProfile profile({
  Set<LayoutAssetProcessingPurpose>? purposes,
  int maxDimension = 512,
  int maxOutputBytes = 2 * 1024 * 1024,
}) => LayoutAssetProcessingProfile(
  id: 'raster-v2',
  version: 2,
  purposes: purposes ?? {
    LayoutAssetProcessingPurpose.thumbnail,
    LayoutAssetProcessingPurpose.preview,
    LayoutAssetProcessingPurpose.optimizedImage,
  },
  maxOutputBytes: maxOutputBytes,
  maxDimension: maxDimension,
);

void main() {
  test('creates bounded PNG renditions and publishes the complete batch once', () async {
    final batches = <List<LayoutRasterRenditionPayload>>[];
    var nextId = 0;
    final processor = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (outputs) async => batches.add(outputs),
      sha256: (_) async => digest,
      createRenditionId: () => 'rendition-${nextId++}',
      clock: () => DateTime.utc(2026),
    );
    final outputs = await processor.process(
      source: source,
      profile: profile(),
      isCancellationRequested: () => false,
    );
    expect(outputs.map((item) => item.purpose), [
      LayoutAssetProcessingPurpose.thumbnail,
      LayoutAssetProcessingPurpose.preview,
      LayoutAssetProcessingPurpose.optimizedImage,
    ]);
    expect(outputs.map((item) => item.width), [320, 512, 512]);
    expect(outputs.map((item) => item.height), [160, 256, 256]);
    expect(outputs.every((item) => item.source.version == 2), isTrue);
    expect(outputs.every((item) => item.mimeType == 'image/png'), isTrue);
    expect(batches, hasLength(1));
    expect(batches.single, hasLength(3));
    expect(batches.single.first.bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
  });

  test('does not upscale small source images', () async {
    final processor = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(width: 12, height: 8),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'small',
    );
    final outputs = await processor.process(
      source: source,
      profile: profile(purposes: {LayoutAssetProcessingPurpose.thumbnail}),
      isCancellationRequested: () => false,
    );
    expect(outputs.single.width, 12);
    expect(outputs.single.height, 8);
  });

  test('cancellation during rendition generation publishes no partial batch', () async {
    var cancelled = false;
    var publishCalls = 0;
    final processor = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async => publishCalls++,
      sha256: (_) async { cancelled = true; return digest; },
      createRenditionId: () => 'cancelled',
    );
    final outputs = await processor.process(
      source: source,
      profile: profile(),
      isCancellationRequested: () => cancelled,
    );
    expect(outputs, isEmpty);
    expect(publishCalls, 0);
  });

  test('rejects unsupported signatures and oversized source bytes', () async {
    final unsupported = LayoutRasterImageProcessor(
      readSource: (_) async => Uint8List.fromList([1, 2, 3, 4]),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
    );
    await expectLater(unsupported.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);

    final oversized = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
      maxSourceBytes: 8,
    );
    await expectLater(oversized.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);
  });

  test('enforces decoded pixel and output byte budgets', () async {
    final pixelLimited = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
      maxDecodedPixels: 100,
    );
    await expectLater(pixelLimited.process(
      source: source, profile: profile(),
      isCancellationRequested: () => false,
    ), throwsFormatException);

    final outputLimited = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
    );
    await expectLater(outputLimited.process(
      source: source,
      profile: profile(
        purposes: {LayoutAssetProcessingPurpose.thumbnail},
        maxOutputBytes: 1,
      ),
      isCancellationRequested: () => false,
    ), throwsFormatException);
  });

  test('rejects invalid host digest before publishing', () async {
    var publishCalls = 0;
    final processor = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async => publishCalls++,
      sha256: (_) async => 'not-a-digest',
      createRenditionId: () => 'bad-digest',
    );
    await expectLater(processor.process(
      source: source,
      profile: profile(purposes: {LayoutAssetProcessingPurpose.thumbnail}),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
    expect(publishCalls, 0);
  });

  test('rejects profiles without raster purposes', () async {
    final processor = LayoutRasterImageProcessor(
      readSource: (_) async => pngBytes(),
      publishRenditions: (_) async {},
      sha256: (_) async => digest,
      createRenditionId: () => 'unused',
    );
    await expectLater(processor.process(
      source: source,
      profile: profile(purposes: {LayoutAssetProcessingPurpose.model3dPreview}),
      isCancellationRequested: () => false,
    ), throwsArgumentError);
  });
}

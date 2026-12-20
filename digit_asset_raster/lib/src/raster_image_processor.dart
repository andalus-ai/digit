import 'dart:typed_data';

import 'package:alhambra_layout_asset_processing/layout_asset_processing.dart';
import 'package:alhambra_layout_core/layout_core.dart';
import 'package:image/image.dart' as img;

typedef LayoutRasterSourceReader = Future<Uint8List> Function(LayoutAssetVersionRef source);
typedef LayoutRasterRenditionIdFactory = String Function();
typedef LayoutRasterDigest = Future<String> Function(Uint8List bytes);
typedef LayoutRasterClock = DateTime Function();

/// One staged output. The host publishes the complete batch atomically.
final class LayoutRasterRenditionPayload {
  LayoutRasterRenditionPayload({required this.rendition, required Uint8List bytes})
      : bytes = Uint8List.fromList(bytes);

  final LayoutAssetRendition rendition;
  final Uint8List bytes;
}

/// The callback must atomically publish all outputs or publish none.
typedef LayoutRasterRenditionPublisher = Future<void> Function(
  List<LayoutRasterRenditionPayload> outputs,
);

/// Raster adapter that generates PNG renditions and delegates source access,
/// atomic publication, hashing and identity allocation to the host.
final class LayoutRasterImageProcessor implements LayoutAssetProcessor {
  LayoutRasterImageProcessor({
    required this.readSource,
    required this.publishRenditions,
    required this.sha256,
    required this.createRenditionId,
    this.clock = _utcNow,
    this.maxSourceBytes = 24 * 1024 * 1024,
    this.maxDecodedPixels = 40 * 1000 * 1000,
  }) {
    if (maxSourceBytes <= 0 || maxDecodedPixels <= 0) {
      throw ArgumentError('Raster input limits must be positive.');
    }
  }

  final LayoutRasterSourceReader readSource;
  final LayoutRasterRenditionPublisher publishRenditions;
  final LayoutRasterDigest sha256;
  final LayoutRasterRenditionIdFactory createRenditionId;
  final LayoutRasterClock clock;
  final int maxSourceBytes;
  final int maxDecodedPixels;

  static DateTime _utcNow() => DateTime.now().toUtc();

  @override
  Future<List<LayoutAssetRendition>> process({
    required LayoutAssetVersionRef source,
    required LayoutAssetProcessingProfile profile,
    required bool Function() isCancellationRequested,
  }) async {
    source.validated();
    profile.validate();
    final requested = profile.purposes.where(_isRasterPurpose).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    if (requested.isEmpty) {
      throw ArgumentError('The profile does not request a raster rendition.');
    }

    final input = await readSource(source);
    if (input.isEmpty || input.length > maxSourceBytes) {
      throw const FormatException('Raster source is empty or exceeds the configured input limit.');
    }
    if (!_hasSupportedSignature(input)) {
      throw const FormatException('Raster source signature is unsupported or invalid.');
    }
    if (isCancellationRequested()) return const [];

    // Decode only the first frame. The host must run this adapter in a bounded
    // worker/isolate because the pixel budget is checked after allocation.
    final decoded = img.decodeImage(input, frame: 0);
    if (decoded == null) {
      throw const FormatException('Unsupported or invalid raster image.');
    }
    if (decoded.width <= 0 || decoded.height <= 0 ||
        decoded.width > maxDecodedPixels ~/ decoded.height) {
      throw const FormatException('Decoded raster dimensions exceed the configured pixel budget.');
    }

    final staged = <LayoutRasterRenditionPayload>[];
    for (final purpose in requested) {
      if (isCancellationRequested()) return const [];
      final target = switch (purpose) {
        LayoutAssetProcessingPurpose.thumbnail => 320,
        LayoutAssetProcessingPurpose.preview => 1280,
        LayoutAssetProcessingPurpose.optimizedImage => profile.maxDimension,
        _ => throw StateError('Unexpected raster purpose.'),
      };
      final maxSide = target < profile.maxDimension ? target : profile.maxDimension;
      final longestSide = decoded.width > decoded.height ? decoded.width : decoded.height;
      final scale = maxSide / longestSide;
      final factor = scale < 1 ? scale : 1.0;
      final width = (decoded.width * factor).round().clamp(1, profile.maxDimension).toInt();
      final height = (decoded.height * factor).round().clamp(1, profile.maxDimension).toInt();
      final resized = width == decoded.width && height == decoded.height
          ? decoded
          : img.copyResize(
              decoded,
              width: width,
              height: height,
              interpolation: img.Interpolation.average,
            );
      final bytes = Uint8List.fromList(img.encodePng(resized));
      if (bytes.isEmpty || bytes.length > profile.maxOutputBytes) {
        throw const FormatException('Generated raster rendition is empty or exceeds the profile output limit.');
      }
      final id = createRenditionId();
      if (id.trim().isEmpty) throw StateError('Rendition ID factory returned a blank identity.');
      final digest = await sha256(bytes);
      final rendition = LayoutAssetRendition(
        id: id,
        source: source,
        purpose: purpose,
        mimeType: 'image/png',
        byteLength: bytes.length,
        sha256: digest,
        profileId: profile.id,
        profileVersion: profile.version,
        createdAtUtc: clock().toUtc(),
        width: resized.width,
        height: resized.height,
      );
      rendition.validate(profile: profile);
      staged.add(LayoutRasterRenditionPayload(rendition: rendition, bytes: bytes));
    }

    if (isCancellationRequested()) return const [];
    // One host transaction prevents partial asset publication if a later
    // rendition fails. Implementations must enforce tenant scope and idempotency.
    await publishRenditions(List.unmodifiable(staged));
    return List.unmodifiable(staged.map((item) => item.rendition));
  }
}

bool _isRasterPurpose(LayoutAssetProcessingPurpose purpose) =>
    purpose == LayoutAssetProcessingPurpose.thumbnail ||
    purpose == LayoutAssetProcessingPurpose.preview ||
    purpose == LayoutAssetProcessingPurpose.optimizedImage;

bool _hasSupportedSignature(Uint8List b) =>
    _hasPngSignature(b) || _hasJpegSignature(b) || _hasGifSignature(b) ||
    _hasWebpSignature(b) || _hasBmpSignature(b) || _hasTiffSignature(b);

bool _hasPngSignature(Uint8List b) => b.length >= 8 &&
    b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4e && b[3] == 0x47 &&
    b[4] == 0x0d && b[5] == 0x0a && b[6] == 0x1a && b[7] == 0x0a;
bool _hasJpegSignature(Uint8List b) =>
    b.length >= 3 && b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff;
bool _hasGifSignature(Uint8List b) => b.length >= 6 &&
    (String.fromCharCodes(b.sublist(0, 6)) == 'GIF87a' ||
     String.fromCharCodes(b.sublist(0, 6)) == 'GIF89a');
bool _hasWebpSignature(Uint8List b) => b.length >= 12 &&
    String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
    String.fromCharCodes(b.sublist(8, 12)) == 'WEBP';
bool _hasBmpSignature(Uint8List b) => b.length >= 2 && b[0] == 0x42 && b[1] == 0x4d;
bool _hasTiffSignature(Uint8List b) => b.length >= 4 &&
    ((b[0] == 0x49 && b[1] == 0x49 && b[2] == 0x2a && b[3] == 0x00) ||
     (b[0] == 0x4d && b[1] == 0x4d && b[2] == 0x00 && b[3] == 0x2a));

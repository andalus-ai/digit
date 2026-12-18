import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_layout_asset_processing/layout_asset_processing.dart';
import 'package:alhambra_layout_core/layout_core.dart';

import 'layout_shape_asset_codec.dart';

typedef LayoutShapeSourceReader = Future<Uint8List> Function(LayoutAssetVersionRef source);
typedef LayoutShapeDigest = Future<String> Function(Uint8List bytes);
typedef LayoutShapeRenditionIdFactory = String Function();
typedef LayoutShapeRenditionPublisher = Future<void> Function(
  List<LayoutShapeRenditionPayload> outputs,
);
typedef LayoutShapeClock = DateTime Function();

final class LayoutShapeRenditionPayload {
  LayoutShapeRenditionPayload({required this.rendition, required Uint8List bytes})
      : bytes = Uint8List.fromList(bytes);
  final LayoutAssetRendition rendition;
  final Uint8List bytes;
}

/// Validates and canonicalizes one path/composite shape definition. It does
/// not render a preview; preview rendering is a separate presentation adapter.
final class LayoutShapeAssetProcessor implements LayoutAssetProcessor {
  LayoutShapeAssetProcessor({
    required this.readSource,
    required this.publishRenditions,
    required this.sha256,
    required this.createRenditionId,
    this.clock = _utcNow,
    this.maxSourceBytes = 2 * 1024 * 1024,
  }) {
    if (maxSourceBytes <= 0) throw ArgumentError('Shape source byte limit must be positive.');
  }

  static DateTime _utcNow() => DateTime.now().toUtc();

  final LayoutShapeSourceReader readSource;
  final LayoutShapeRenditionPublisher publishRenditions;
  final LayoutShapeDigest sha256;
  final LayoutShapeRenditionIdFactory createRenditionId;
  final LayoutShapeClock clock;
  final int maxSourceBytes;

  @override
  Future<List<LayoutAssetRendition>> process({
    required LayoutAssetVersionRef source,
    required LayoutAssetProcessingProfile profile,
    required bool Function() isCancellationRequested,
  }) async {
    source.validated();
    profile.validate();
    if (!profile.purposes.contains(LayoutAssetProcessingPurpose.custom)) {
      throw ArgumentError('The processing profile must request custom shape validation.');
    }
    final input = await readSource(source);
    if (input.isEmpty || input.length > maxSourceBytes) {
      throw const FormatException('Shape definition is empty or exceeds the byte limit.');
    }
    if (isCancellationRequested()) return const [];

    final decoded = LayoutShapeAssetCodec.decode(utf8.decode(input, allowMalformed: false));
    if (decoded.reference.assetId != source.assetId ||
        decoded.reference.version != source.version) {
      throw const FormatException('Shape definition identity does not match the requested source version.');
    }
    final normalized = Uint8List.fromList(utf8.encode(LayoutShapeAssetCodec.encode(decoded)));
    if (normalized.length > profile.maxOutputBytes) {
      throw const FormatException('Canonical shape output exceeds the processing profile byte limit.');
    }
    if (isCancellationRequested()) return const [];

    final id = createRenditionId();
    if (id.trim().isEmpty) throw StateError('Rendition ID factory returned a blank identity.');
    final digest = await sha256(normalized);
    final rendition = LayoutAssetRendition(
      id: id,
      source: source,
      purpose: LayoutAssetProcessingPurpose.custom,
      mimeType: 'application/vnd.alhambra.layout-shape+json',
      byteLength: normalized.length,
      sha256: digest,
      profileId: profile.id,
      profileVersion: profile.version,
      createdAtUtc: clock().toUtc(),
    );
    rendition.validate(profile: profile);
    if (isCancellationRequested()) return const [];
    await publishRenditions([
      LayoutShapeRenditionPayload(rendition: rendition, bytes: normalized),
    ]);
    return [rendition];
  }
}

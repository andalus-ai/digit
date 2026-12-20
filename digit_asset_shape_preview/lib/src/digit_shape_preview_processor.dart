import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_layout_asset_processing/layout_asset_processing.dart';
import 'package:alhambra_layout_asset_shape/layout_asset_shape.dart';
import 'package:alhambra_layout_core/layout_core.dart';

import 'layout_shape_preview_renderer.dart';

typedef LayoutShapePreviewSourceReader = Future<Uint8List> Function(LayoutAssetVersionRef source);
typedef LayoutShapePreviewCatalogResolver = Future<LayoutShapeCatalogSnapshot> Function(
  LayoutShapeAssetDefinition root,
);
typedef LayoutShapePreviewDigest = Future<String> Function(Uint8List bytes);
typedef LayoutShapePreviewIdFactory = String Function();
typedef LayoutShapePreviewPublisher = Future<void> Function(
  List<LayoutShapePreviewPayload> outputs,
);
typedef LayoutShapePreviewClock = DateTime Function();

final class LayoutShapePreviewPayload {
  LayoutShapePreviewPayload({required this.rendition, required Uint8List bytes})
      : bytes = Uint8List.fromList(bytes);
  final LayoutAssetRendition rendition;
  final Uint8List bytes;
}

/// M24 adapter that resolves a validated shape catalog and publishes a PNG
/// preview as an immutable rendition. Source and catalog resolution are host-owned.
final class LayoutShapePreviewProcessor implements LayoutAssetProcessor {
  LayoutShapePreviewProcessor({
    required this.readSource,
    required this.resolveCatalog,
    required this.publishRenditions,
    required this.sha256,
    required this.createRenditionId,
    this.renderer = const LayoutShapePreviewRenderer(),
    this.clock = _utcNow,
    this.maxSourceBytes = 2 * 1024 * 1024,
  }) {
    if (maxSourceBytes <= 0) throw ArgumentError('Shape preview source limit must be positive.');
  }

  static DateTime _utcNow() => DateTime.now().toUtc();
  final LayoutShapePreviewSourceReader readSource;
  final LayoutShapePreviewCatalogResolver resolveCatalog;
  final LayoutShapePreviewPublisher publishRenditions;
  final LayoutShapePreviewDigest sha256;
  final LayoutShapePreviewIdFactory createRenditionId;
  final LayoutShapePreviewRenderer renderer;
  final LayoutShapePreviewClock clock;
  final int maxSourceBytes;

  @override
  Future<List<LayoutAssetRendition>> process({
    required LayoutAssetVersionRef source,
    required LayoutAssetProcessingProfile profile,
    required bool Function() isCancellationRequested,
  }) async {
    source.validated();
    profile.validate();
    if (!profile.purposes.contains(LayoutAssetProcessingPurpose.shapePreview)) {
      throw ArgumentError('The processing profile must request shapePreview.');
    }

    final input = await readSource(source);
    if (input.isEmpty || input.length > maxSourceBytes) {
      throw const FormatException('Shape preview source is empty or exceeds the byte limit.');
    }
    if (isCancellationRequested()) return const [];
    final root = LayoutShapeAssetCodec.decode(utf8.decode(input, allowMalformed: false));
    if (root.reference.assetId != source.assetId || root.reference.version != source.version) {
      throw const FormatException('Shape preview source identity does not match its exact version pin.');
    }

    final catalog = await resolveCatalog(root);
    catalog.validate();
    final rootKey = '${root.reference.assetId}@${root.reference.version}';
    final catalogRoot = catalog.shapes.where((item) =>
      '${item.reference.assetId}@${item.reference.version}' == rootKey);
    if (catalogRoot.length != 1 ||
        LayoutShapeAssetCodec.encode(catalogRoot.single) != LayoutShapeAssetCodec.encode(root)) {
      throw const FormatException('Resolved catalog must contain the exact source shape definition.');
    }
    if (isCancellationRequested()) return const [];

    if (profile.maxDimension < 64) {
      throw ArgumentError('Shape preview profiles require at least 64 pixels.');
    }
    final size = profile.maxDimension < 512 ? profile.maxDimension : 512;
    final bytes = renderer.render(shape: root, catalog: catalog, size: size);
    if (bytes.isEmpty || bytes.length > profile.maxOutputBytes) {
      throw const FormatException('Generated shape preview exceeds the profile output byte limit.');
    }
    if (isCancellationRequested()) return const [];

    final id = createRenditionId();
    if (id.trim().isEmpty) throw StateError('Shape preview rendition ID factory returned a blank ID.');
    final digest = await sha256(bytes);
    final rendition = LayoutAssetRendition(
      id: id,
      source: source,
      purpose: LayoutAssetProcessingPurpose.shapePreview,
      mimeType: 'image/png',
      byteLength: bytes.length,
      sha256: digest,
      profileId: profile.id,
      profileVersion: profile.version,
      createdAtUtc: clock().toUtc(),
      width: size,
      height: size,
    );
    rendition.validate(profile: profile);
    if (isCancellationRequested()) return const [];
    await publishRenditions([
      LayoutShapePreviewPayload(rendition: rendition, bytes: bytes),
    ]);
    return [rendition];
  }
}

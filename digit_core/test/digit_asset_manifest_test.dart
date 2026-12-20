import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('LayoutAssetManifest', () {
    final manifest = LayoutAssetManifest(
      layoutId: 'floor-main',
      assets: [
        LayoutAssetReference(
          id: 'asset-logo-01',
          kind: 'image',
          mimeType: 'image/png',
          fileName: 'brand-logo.png',
          byteLength: 2048,
          sha256: List.filled(64, 'a').join(),
          width: 512,
          height: 256,
        ),
        LayoutAssetReference(
          id: 'asset-vector-01',
          kind: 'svg',
          mimeType: 'image/svg+xml',
          fileName: 'floor-symbols.svg',
          byteLength: 1024,
        ),
      ],
    );

    test('round-trips stable metadata and preserves manifest order', () {
      final decoded = LayoutAssetManifest.decode(manifest.encode(pretty: true));
      expect(decoded.layoutId, 'floor-main');
      expect(decoded.assets, hasLength(2));
      expect(decoded.assets.first.id, 'asset-logo-01');
      expect(decoded.assets.first.sha256, 'a' * 64);
      expect(decoded.assetById('asset-vector-01')!.mimeType, 'image/svg+xml');
    });

    test('rejects duplicate asset IDs', () {
      final asset = manifest.assets.first;
      expect(
        () => LayoutAssetManifest(layoutId: 'x', assets: [asset, asset]),
        throwsArgumentError,
      );
    });

    test('rejects unsafe filenames, invalid hashes and incomplete dimensions', () {
      expect(
        () => LayoutAssetReference(
          id: 'a', kind: 'image', mimeType: 'image/png',
          fileName: '../secret.png', byteLength: 20,
        ),
        throwsArgumentError,
      );
      expect(
        () => LayoutAssetReference(
          id: 'a', kind: 'image', mimeType: 'image/png',
          fileName: 'a.png', byteLength: 20, sha256: 'bad',
        ),
        throwsArgumentError,
      );
      expect(
        () => LayoutAssetReference(
          id: 'a', kind: 'image', mimeType: 'image/png',
          fileName: 'a.png', byteLength: 20, width: 10,
        ),
        throwsArgumentError,
      );
    });

    test('rejects unsupported schema versions and malformed manifests', () {
      expect(
        () => LayoutAssetManifest.fromJson({
          'schema': layoutAssetManifestSchema,
          'schemaVersion': 2,
          'layoutId': 'x',
          'assets': [],
        }),
        throwsUnsupportedError,
      );
      expect(
        () => LayoutAssetManifest.fromJson({
          'schema': layoutAssetManifestSchema,
          'schemaVersion': 1,
          'layoutId': 'x',
          'assets': [
            {'id': 'a'},
          ],
        }),
        throwsFormatException,
      );
    });
  });
}

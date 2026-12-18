import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  final digest = List.filled(64, 'a').join();
  final document = LayoutDocument(
    id: 'floor-main',
    nodes: [
      LayoutNode(
        id: 'background-node',
        kind: 'layout.background',
        geometry: const LayoutRect(left: 0, top: 0, width: 400, height: 300),
        properties: {'assetId': 'asset-background'},
      ),
    ],
  );
  final asset = LayoutAssetReference(
    id: 'asset-background',
    kind: 'image',
    mimeType: 'image/png',
    fileName: 'floor.png',
    byteLength: 3,
    sha256: digest,
    width: 400,
    height: 300,
  );

  LayoutPortablePackage createPackage({List<int>? bytes}) => LayoutPortablePackage(
        document: document,
        assetManifest: LayoutAssetManifest(layoutId: 'floor-main', assets: [asset]),
        assetBytes: {'asset-background': bytes ?? [1, 2, 3]},
        assetUsages: [
          LayoutAssetUsage(
            assetId: 'asset-background',
            nodeId: 'background-node',
            role: 'background',
          ),
        ],
      );

  group('LayoutPortablePackage', () {
    test('round-trips the index and keeps binary bytes separate', () {
      final package = createPackage();
      final decoded = LayoutPortablePackage.fromIndexJson(
        package.encodeIndex(pretty: true),
        assetBytes: package.assetBytes,
      );
      expect(decoded.document.id, 'floor-main');
      expect(decoded.assetManifest.assetById('asset-background')!.fileName, 'floor.png');
      expect(decoded.assetUsages.single.role, 'background');
      expect(decoded.assetBytes['asset-background'], [1, 2, 3]);
      decoded.validateIntegrity(sha256: (_) => digest);
    });

    test('rejects layout identity and binary/manifest mismatches', () {
      expect(
        () => LayoutPortablePackage(
          document: document,
          assetManifest: LayoutAssetManifest(layoutId: 'another-layout', assets: [asset]),
          assetBytes: {'asset-background': [1, 2, 3]},
          assetUsages: [
            LayoutAssetUsage(assetId: 'asset-background', nodeId: 'background-node'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => LayoutPortablePackage(
          document: document,
          assetManifest: LayoutAssetManifest(layoutId: 'floor-main', assets: [asset]),
          assetBytes: {},
          assetUsages: [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects missing node/asset references and unreferenced assets', () {
      expect(
        () => LayoutPortablePackage(
          document: document,
          assetManifest: LayoutAssetManifest(layoutId: 'floor-main', assets: [asset]),
          assetBytes: {'asset-background': [1, 2, 3]},
          assetUsages: [
            LayoutAssetUsage(assetId: 'asset-background', nodeId: 'missing-node'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => LayoutPortablePackage(
          document: document,
          assetManifest: LayoutAssetManifest(layoutId: 'floor-main', assets: [asset]),
          assetBytes: {'asset-background': [1, 2, 3]},
          assetUsages: [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects binary values outside the byte range', () {
      expect(
        () => createPackage(bytes: [1, 256]),
        throwsArgumentError,
      );
      expect(
        () => createPackage(bytes: [-1, 2]),
        throwsArgumentError,
      );
    });

    test('validates byte length and supplied SHA-256 digest', () {
      expect(
        () => createPackage(bytes: [1, 2]).validateIntegrity(sha256: (_) => digest),
        throwsFormatException,
      );
      expect(
        () => createPackage().validateIntegrity(sha256: (_) => List.filled(64, 'b').join()),
        throwsFormatException,
      );
    });

    test('rejects unsupported package versions and malformed index', () {
      expect(
        () => LayoutPortablePackage.fromIndexJson(
          '{"schema":"alhambra.layout.package","schemaVersion":2}',
          assetBytes: {},
        ),
        throwsUnsupportedError,
      );
      expect(
        () => LayoutPortablePackage.fromIndexJson('{}', assetBytes: {}),
        throwsFormatException,
      );
    });

    test('returns defensive copies of asset bytes', () {
      final package = createPackage();
      final bytes = package.assetBytes['asset-background']!;
      expect(() => bytes.add(4), throwsUnsupportedError);
    });
  });
}

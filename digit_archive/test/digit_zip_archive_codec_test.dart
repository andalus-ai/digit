import 'dart:typed_data';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_archive/digit_archive.dart';
import 'package:archive/archive.dart';
import 'package:test/test.dart';

void main() {
  final digest = List.filled(64, 'a').join();
  final document = LayoutDocument(
    id: 'venue-floor',
    nodes: [
      LayoutNode(
        id: 'background',
        kind: 'layout.background',
        geometry: const LayoutRect(left: 0, top: 0, width: 800, height: 600),
      ),
    ],
  );
  final asset = LayoutAssetReference(
    id: 'asset/background:floor',
    kind: 'image',
    mimeType: 'image/png',
    fileName: 'floor.png',
    byteLength: 4,
    sha256: digest,
    width: 800,
    height: 600,
  );
  final package = LayoutPortablePackage(
    document: document,
    assetManifest: LayoutAssetManifest(layoutId: 'venue-floor', assets: [asset]),
    assetBytes: {asset.id: [1, 2, 3, 4]},
    assetUsages: [
      LayoutAssetUsage(assetId: asset.id, nodeId: 'background', role: 'background'),
    ],
  );

  group('LayoutZipArchiveCodec', () {
    test('round-trips the index and binary assets', () {
      final codec = LayoutZipArchiveCodec();
      final bytes = codec.encode(package, sha256: (_) => digest);
      final preview = codec.decode(bytes, sha256: (_) => digest);

      expect(preview.package.document.id, 'venue-floor');
      expect(preview.package.assetManifest.assetById(asset.id)!.fileName, 'floor.png');
      expect(preview.package.assetBytes[asset.id], [1, 2, 3, 4]);
      expect(preview.assetCount, 1);
      expect(preview.expandedByteLength, greaterThan(4));
    });


    test('adapts a seekable source to archive InputStream without copying it', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final source = _TrackingArchiveSource(encoded);
      final codec = LayoutZipArchiveCodec();

      codec.preflightSource(source);
      final input = LayoutArchiveInputStream(source);
      final decoded = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );

      expect(decoded.map((file) => file.name), contains(layoutPackageIndexEntry));
      expect(decoded.map((file) => file.name).any((name) => name.startsWith('layout/assets/')), isTrue);
      expect(source.reads, isNotEmpty);
      input.closeSync();
      // Closing the view must not close or invalidate the caller-owned source.
      codec.preflightSource(source);
    });

    test('keeps independent cursors for bounded source subsets', () {
      final source = _TrackingArchiveSource([10, 20, 30, 40, 50, 60]);
      final input = LayoutArchiveInputStream(source, offset: 1, length: 4);
      final subset = input.subset(position: 1, length: 2);

      expect(input.readByte(), 20);
      expect(subset.readByte(), 30);
      expect(subset.readByte(), 40);
      expect(subset.isEOS, isTrue);
      expect(input.position, 1);
      expect(input.length, 3);
      expect(() => subset.readByte(), throwsRangeError);
    });

    test('rejects invalid seek and source windows', () {
      final source = _TrackingArchiveSource([1, 2, 3]);
      final input = LayoutArchiveInputStream(source);

      expect(() => input.setPosition(4), throwsRangeError);
      expect(() => LayoutArchiveInputStream(source, offset: 2, length: 2), throwsRangeError);
      expect(() => input.subset(position: -1), throwsRangeError);
    });

    test('preflights a caller-owned random-access source', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final source = _TrackingArchiveSource(encoded);

      LayoutZipArchiveCodec().preflightSource(source);

      expect(source.reads, isNotEmpty);
      expect(
        source.reads.every(
          (range) =>
              range.$1 >= 0 &&
              range.$2 >= 0 &&
              range.$1 <= encoded.length - range.$2,
        ),
        isTrue,
      );
    });

    test('bounds EOCD discovery to the ZIP comment window', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final withMaximumComment = <int>[
        ...encoded,
        ...List<int>.filled(0xffff, 0),
      ];
      withMaximumComment[encoded.length - 2] = 0xff;
      withMaximumComment[encoded.length - 1] = 0xff;
      final source = _TrackingArchiveSource(withMaximumComment);

      LayoutZipArchiveCodec().preflightSource(source);

      expect(source.reads.first, (withMaximumComment.length - 65557, 65557));
      expect(source.reads.every((range) => range.$2 <= 65557), isTrue);
    });

    test('rejects an oversized random-access source before reading it', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final source = _TrackingArchiveSource(encoded);
      final codec = LayoutZipArchiveCodec(
        limits: LayoutArchiveLimits(maxArchiveBytes: encoded.length - 1),
      );

      expect(() => codec.preflightSource(source), throwsFormatException);
      expect(source.reads, isEmpty);
    });

    test('rejects an archive that exceeds compressed input limit', () {
      final codec = LayoutZipArchiveCodec(
        limits: const LayoutArchiveLimits(maxArchiveBytes: 4),
      );
      expect(
        () => codec.decode([1, 2, 3, 4, 5], sha256: (_) => digest),
        throwsFormatException,
      );
    });

    test('rejects declared expanded size before reading package entries', () {
      final codec = LayoutZipArchiveCodec(
        limits: const LayoutArchiveLimits(maxTotalExpandedBytes: 8),
      );
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      expect(
        () => codec.decode(encoded, sha256: (_) => digest),
        throwsFormatException,
      );
    });

    test('rejects an unexpected ZIP entry', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final decoded = ZipDecoder().decodeBytes(encoded);
      decoded.addFile(ArchiveFile('layout/extra.txt', 1, [65]));
      final tampered = ZipEncoder().encodeBytes(decoded);

      expect(
        () => LayoutZipArchiveCodec().decode(tampered, sha256: (_) => digest),
        throwsFormatException,
      );
    });

    test('rejects digest mismatch before returning an import preview', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      expect(
        () => LayoutZipArchiveCodec().decode(
          encoded,
          sha256: (_) => List.filled(64, 'b').join(),
        ),
        throwsFormatException,
      );
    });

    test('rejects oversized asset and index limits during export', () {
      final codec = LayoutZipArchiveCodec(
        limits: const LayoutArchiveLimits(maxAssetBytes: 2),
      );
      expect(
        () => codec.encode(package, sha256: (_) => digest),
        throwsArgumentError,
      );
    });

    test('counts expanded bytes exactly once and accepts the exact limit', () {
      final indexLength = package.encodeIndex().length;
      const assetLength = 4;
      final codec = LayoutZipArchiveCodec(
        limits: LayoutArchiveLimits(
          maxTotalExpandedBytes: indexLength + assetLength,
        ),
      );
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final preview = codec.decode(encoded, sha256: (_) => digest);

      expect(preview.expandedByteLength, indexLength + assetLength);
    });

    test('rejects compression ratios above the configured limit', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      final codec = LayoutZipArchiveCodec(limits: const LayoutArchiveLimits(maxCompressionRatio: 1));
      expect(() => codec.decode(encoded, sha256: (_) => digest), throwsFormatException);
    });

    test('rejects truncated ZIP metadata before decoding', () {
      final encoded = LayoutZipArchiveCodec().encode(package, sha256: (_) => digest);
      expect(
        () => LayoutZipArchiveCodec().decode(encoded.sublist(0, encoded.length - 8), sha256: (_) => digest),
        throwsFormatException,
      );
    });

    test('rejects invalid configured limits', () {
      expect(
        () => LayoutZipArchiveCodec(
          limits: const LayoutArchiveLimits(maxAssetCount: 0),
        ),
        throwsArgumentError,
      );
    });
  });
}


final class _TrackingArchiveSource implements LayoutArchiveRandomAccessSource {
  _TrackingArchiveSource(this.bytes);

  final List<int> bytes;
  final reads = <(int, int)>[];

  @override
  int get length => bytes.length;

  @override
  Uint8List readRange(int offset, int length) {
    if (offset < 0 || length < 0 || offset > bytes.length - length) {
      throw RangeError('Out-of-bounds test read.');
    }
    reads.add((offset, length));
    return Uint8List.fromList(bytes.sublist(offset, offset + length));
  }
}

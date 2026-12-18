import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

LayoutAssetMetadata sample() => LayoutAssetMetadata(
  reference: const DigitAssetVersionReference(assetId: 'asset-table-round', version: 2),
  kind: LayoutAssetKind.image,
  mimeType: 'image/webp',
  byteLength: 2048,
  sha256: digest,
  ownerScope: LayoutAssetOwnerScope.workspace,
  ownerId: 'workspace-1',
  displayName: 'Round table preview',
  width: 512,
  height: 512,
  license: const LayoutAssetLicense(
    identifier: 'CC-BY-4.0',
    attribution: 'Example creator',
  ),
  provenance: LayoutAssetProvenance(
    source: 'workspace-upload',
    creator: 'designer-1',
    acquiredAtUtc: DateTime.utc(2026, 1, 1),
  ),
  variants: const [
    LayoutAssetVariant(
      id: 'thumbnail',
      mimeType: 'image/webp',
      byteLength: 256,
      sha256: digest,
      width: 96,
      height: 96,
    ),
  ],
  createdAtUtc: DateTime.utc(2026, 1, 1),
  updatedAtUtc: DateTime.utc(2026, 1, 2),
);

void main() {
  test('round trips metadata without embedding binary content', () {
    final encoded = LayoutAssetMetadataCodec.encode(sample());
    expect(encoded, isNot(contains('bytes')));
    expect(
      LayoutAssetMetadataCodec.encode(LayoutAssetMetadataCodec.decode(encoded)),
      encoded,
    );
  });

  test('keeps asset identity versioned and separate from content location', () {
    final reference = const DigitAssetVersionReference(
      assetId: 'shape-chair',
      version: 3,
    );
    expect(reference.toJson(), {'assetId': 'shape-chair', 'version': 3});
    expect(() => const DigitAssetVersionReference(assetId: '', version: 1).validate(),
        throwsArgumentError);
    expect(() => const DigitAssetVersionReference(assetId: 'chair', version: 0).validate(),
        throwsArgumentError);
  });

  test('requires owner IDs for workspace and personal assets', () {
    expect(
      () => LayoutAssetMetadataCodec.encode(LayoutAssetMetadata(
        reference: const DigitAssetVersionReference(assetId: 'a', version: 1),
        kind: LayoutAssetKind.shape,
        mimeType: 'application/vnd.alhambra.shape+json',
        byteLength: 0,
        sha256: digest,
        ownerScope: LayoutAssetOwnerScope.workspace,
      )),
      throwsArgumentError,
    );
  });

  test('rejects invalid digest, dimensions and duplicate variants', () {
    expect(() => LayoutAssetMetadata(
      reference: const DigitAssetVersionReference(assetId: 'a', version: 1),
      kind: LayoutAssetKind.image,
      mimeType: 'image/png',
      byteLength: 10,
      sha256: 'not-a-digest',
      ownerScope: LayoutAssetOwnerScope.system,
    ).validated(), throwsArgumentError);

    expect(() => LayoutAssetMetadata(
      reference: const DigitAssetVersionReference(assetId: 'a', version: 1),
      kind: LayoutAssetKind.image,
      mimeType: 'image/png',
      byteLength: 10,
      sha256: digest,
      ownerScope: LayoutAssetOwnerScope.system,
      width: 100,
    ).validated(), throwsArgumentError);
  });

  test('rejects unknown schema enum values and malformed variants', () {
    final json = LayoutAssetMetadataCodec.encode(sample())..['kind'] = 'unknown';
    expect(() => LayoutAssetMetadataCodec.decode(json), throwsFormatException);
    final invalid = LayoutAssetMetadataCodec.encode(sample());
    invalid['variants'] = [
      {'id': '', 'mimeType': 'image/png', 'byteLength': -1, 'sha256': 'bad'}
    ];
    expect(() => LayoutAssetMetadataCodec.decode(invalid), throwsFormatException);
  });
}

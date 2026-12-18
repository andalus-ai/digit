import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

void main() {
  group('LayoutAssetImportPolicy', () {
    const limits = LayoutAssetImportLimits(
      maxFileBytes: 1000,
      maxRasterDimension: 1000,
      maxRasterPixels: 500000,
      maxSvgBytes: 500,
    );

    test('accepts inspected PNG and derives aspect ratio', () {
      final result = LayoutAssetImportPolicy(limits: limits).assess(
        const LayoutAssetImportInspection(
          detectedMimeType: 'IMAGE/PNG',
          byteLength: 500,
          width: 800,
          height: 400,
        ),
      );
      expect(result.format, LayoutAssetImportFormat.png);
      expect(result.pixelCount, 320000);
      expect(result.aspectRatio, 2);
    });

    test('accepts sanitized SVG without external references', () {
      final result = LayoutAssetImportPolicy(limits: limits).assess(
        const LayoutAssetImportInspection(
          detectedMimeType: 'image/svg+xml',
          byteLength: 200,
          svgSanitized: true,
        ),
      );
      expect(result.format, LayoutAssetImportFormat.svg);
    });

    test('rejects unsupported types and missing inspected dimensions', () {
      final policy = LayoutAssetImportPolicy(limits: limits);
      expect(
        () => policy.assess(const LayoutAssetImportInspection(
          detectedMimeType: 'image/gif',
          byteLength: 20,
        )),
        throwsFormatException,
      );
      expect(
        () => policy.assess(const LayoutAssetImportInspection(
          detectedMimeType: 'image/png',
          byteLength: 20,
        )),
        throwsFormatException,
      );
    });

    test('rejects oversized and decompression-bomb-like raster dimensions', () {
      final policy = LayoutAssetImportPolicy(limits: limits);
      expect(
        () => policy.assess(const LayoutAssetImportInspection(
          detectedMimeType: 'image/jpeg',
          byteLength: 20,
          width: 1001,
          height: 1,
        )),
        throwsFormatException,
      );
      expect(
        () => policy.assess(const LayoutAssetImportInspection(
          detectedMimeType: 'image/webp',
          byteLength: 20,
          width: 1000,
          height: 1000,
        )),
        throwsFormatException,
      );
    });

    test('rejects SVG with active content, external refs or no sanitizer', () {
      final policy = LayoutAssetImportPolicy(limits: limits);
      for (final inspection in [
        const LayoutAssetImportInspection(
          detectedMimeType: 'image/svg+xml',
          byteLength: 20,
        ),
        const LayoutAssetImportInspection(
          detectedMimeType: 'image/svg+xml',
          byteLength: 20,
          svgSanitized: true,
          svgHasActiveContent: true,
        ),
        const LayoutAssetImportInspection(
          detectedMimeType: 'image/svg+xml',
          byteLength: 20,
          svgSanitized: true,
          svgHasExternalReferences: true,
        ),
      ]) {
        expect(() => policy.assess(inspection), throwsFormatException);
      }
    });
  });

  group('LayoutAssetPreviewSpec', () {
    test('validates bounded preset renditions', () {
      LayoutAssetPreviewPresets.thumbnail.validate();
      LayoutAssetPreviewPresets.editorPreview.validate();
      expect(LayoutAssetPreviewPresets.thumbnail.maxWidth, 160);
      expect(LayoutAssetPreviewPresets.editorPreview.maxWidth, 1024);
    });

    test('rejects unsafe or malformed preview requests', () {
      expect(
        () => const LayoutAssetPreviewSpec(
          id: 'bad',
          outputMimeType: 'image/svg+xml',
        ).validate(),
        throwsArgumentError,
      );
      expect(
        () => const LayoutAssetPreviewSpec(id: 'bad', quality: 101).validate(),
        throwsArgumentError,
      );
    });
  });
}

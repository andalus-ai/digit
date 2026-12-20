import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_layout_asset_processing/layout_asset_processing.dart';
import 'package:alhambra_layout_core/layout_core.dart';
import 'package:xml/xml.dart';

typedef LayoutVectorSourceReader = Future<Uint8List> Function(LayoutAssetVersionRef source);
typedef LayoutVectorDigest = Future<String> Function(Uint8List bytes);
typedef LayoutVectorRenditionIdFactory = String Function();
typedef LayoutVectorRenditionPublisher = Future<void> Function(
  List<LayoutVectorRenditionPayload> outputs,
);
typedef LayoutVectorClock = DateTime Function();

final class LayoutVectorRenditionPayload {
  LayoutVectorRenditionPayload({required this.rendition, required Uint8List bytes})
      : bytes = Uint8List.fromList(bytes);

  final LayoutAssetRendition rendition;
  final Uint8List bytes;
}

final class LayoutSvgSanitizationLimits {
  const LayoutSvgSanitizationLimits({
    this.maxSourceBytes = 2 * 1024 * 1024,
    this.maxOutputBytes = 2 * 1024 * 1024,
    this.maxElements = 10000,
    this.maxDepth = 64,
  });

  final int maxSourceBytes;
  final int maxOutputBytes;
  final int maxElements;
  final int maxDepth;

  void validate() {
    if (maxSourceBytes <= 0 || maxOutputBytes <= 0 ||
        maxElements <= 0 || maxDepth <= 0) {
      throw ArgumentError('SVG sanitization limits must be positive.');
    }
  }
}

/// Strict allow-list SVG processor. It emits a reduced static SVG subset:
/// no scripts, CSS, event handlers, foreign objects, hrefs or external URLs.
final class LayoutSvgAssetProcessor implements LayoutAssetProcessor {
  LayoutSvgAssetProcessor({
    required this.readSource,
    required this.publishRenditions,
    required this.sha256,
    required this.createRenditionId,
    this.clock = _utcNow,
    this.limits = const LayoutSvgSanitizationLimits(),
  }) {
    limits.validate();
  }

  static const _svgNamespace = 'http://www.w3.org/2000/svg';
  final LayoutVectorSourceReader readSource;
  final LayoutVectorRenditionPublisher publishRenditions;
  final LayoutVectorDigest sha256;
  final LayoutVectorRenditionIdFactory createRenditionId;
  final LayoutVectorClock clock;
  final LayoutSvgSanitizationLimits limits;

  static DateTime _utcNow() => DateTime.now().toUtc();

  @override
  Future<List<LayoutAssetRendition>> process({
    required LayoutAssetVersionRef source,
    required LayoutAssetProcessingProfile profile,
    required bool Function() isCancellationRequested,
  }) async {
    source.validated();
    profile.validate();
    if (!profile.purposes.contains(LayoutAssetProcessingPurpose.sanitizedVector)) {
      throw ArgumentError('The processing profile must request sanitizedVector.');
    }

    final input = await readSource(source);
    if (input.isEmpty || input.length > limits.maxSourceBytes) {
      throw const FormatException('SVG source is empty or exceeds the configured byte limit.');
    }
    if (isCancellationRequested()) return const [];

    final sourceText = utf8.decode(input, allowMalformed: false);
    if (RegExp(r'<!\s*(DOCTYPE|ENTITY)', caseSensitive: false).hasMatch(sourceText)) {
      throw const FormatException('SVG document types and entity declarations are not allowed.');
    }

    final document = XmlDocument.parse(sourceText);
    final root = document.rootElement;
    if (root.name.local != 'svg' || root.name.namespaceUri != _svgNamespace) {
      throw const FormatException('The document root must be an SVG-namespace svg element.');
    }

    final viewBox = _parseViewBox(root);
    if (viewBox.width > profile.maxDimension || viewBox.height > profile.maxDimension) {
      throw const FormatException('SVG viewBox exceeds the processing profile dimension limit.');
    }

    final ids = <String>{};
    final references = <String>{};
    var elementCount = 0;
    final sanitized = _serializeElement(
      root,
      depth: 1,
      isRoot: true,
      ids: ids,
      references: references,
      countElement: () {
        elementCount++;
        if (elementCount > limits.maxElements) {
          throw const FormatException('SVG exceeds the configured element count.');
        }
      },
    );
    if (references.difference(ids).isNotEmpty) {
      throw const FormatException('SVG contains a reference to an unknown local ID.');
    }

    final outputBytes = Uint8List.fromList(utf8.encode(sanitized));
    if (outputBytes.isEmpty || outputBytes.length > limits.maxOutputBytes ||
        outputBytes.length > profile.maxOutputBytes) {
      throw const FormatException('Sanitized SVG exceeds the configured output byte limit.');
    }
    if (isCancellationRequested()) return const [];

    final id = createRenditionId();
    if (id.trim().isEmpty) throw StateError('Rendition ID factory returned a blank identity.');
    final digest = await sha256(outputBytes);
    final rendition = LayoutAssetRendition(
      id: id,
      source: source,
      purpose: LayoutAssetProcessingPurpose.sanitizedVector,
      mimeType: 'image/svg+xml',
      byteLength: outputBytes.length,
      sha256: digest,
      profileId: profile.id,
      profileVersion: profile.version,
      createdAtUtc: clock().toUtc(),
    );
    rendition.validate(profile: profile);
    if (isCancellationRequested()) return const [];
    await publishRenditions([
      LayoutVectorRenditionPayload(rendition: rendition, bytes: outputBytes),
    ]);
    return [rendition];
  }

  _SvgViewBox _parseViewBox(XmlElement root) {
    final raw = root.getAttribute('viewBox');
    if (raw == null) throw const FormatException('SVG requires a viewBox.');
    final values = raw.trim().split(RegExp(r'[\s,]+'));
    if (values.length != 4) throw const FormatException('SVG viewBox must contain four numbers.');
    final numbers = values.map(double.tryParse).toList();
    if (numbers.any((value) => value == null || !value.isFinite)) {
      throw const FormatException('SVG viewBox values must be finite numbers.');
    }
    final width = numbers[2]!;
    final height = numbers[3]!;
    if (width <= 0 || height <= 0) {
      throw const FormatException('SVG viewBox width and height must be positive.');
    }
    return _SvgViewBox(width, height);
  }

  String _serializeElement(
    XmlElement element, {
    required int depth,
    required bool isRoot,
    required Set<String> ids,
    required Set<String> references,
    required void Function() countElement,
  }) {
    if (depth > limits.maxDepth) throw const FormatException('SVG nesting exceeds the configured depth.');
    if (element.name.namespaceUri != _svgNamespace ||
        !_allowedElements.contains(element.name.local)) {
      throw FormatException('Unsupported SVG element: ${element.name.local}.');
    }
    countElement();

    final name = element.name.local;
    final attributes = <String, String>{};
    for (final attribute in element.attributes) {
      final key = attribute.name.local;
      final prefix = attribute.name.prefix;
      if (key == 'xmlns' && isRoot && attribute.value == _svgNamespace) continue;
      if (prefix != null || !_allowedAttributes.contains(key) ||
          !_allowedAttributesForElement[name]!.contains(key)) {
        throw FormatException('Unsupported SVG attribute: $key on $name.');
      }
      final value = attribute.value;
      if (value.length > 4096 || _containsUnsafeValue(value)) {
        throw FormatException('Unsafe or oversized SVG attribute value: $key.');
      }
      if (key == 'id') {
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_.:-]{0,127}$').hasMatch(value) ||
            !ids.add(value)) {
          throw const FormatException('SVG IDs must be valid and unique.');
        }
      }
      for (final match in RegExp(r'url\(\s*([^)]*?)\s*\)', caseSensitive: false).allMatches(value)) {
        final target = match.group(1)!.trim();
        if (!target.startsWith('#') || target.length < 2) {
          throw const FormatException('Only local fragment URL references are allowed in SVG.');
        }
        references.add(target.substring(1));
      }
      attributes[key] = value;
    }

    if (isRoot) {
      if (!attributes.containsKey('viewBox')) {
        throw const FormatException('SVG requires a viewBox attribute.');
      }
      attributes.remove('xmlns');
    }

    final buffer = StringBuffer('<$name');
    if (isRoot) buffer.write(' xmlns="$_svgNamespace"');
    for (final key in attributes.keys.toList()..sort()) {
      if (key == 'xmlns') continue;
      buffer.write(' $key="${_escapeAttribute(attributes[key]!)}"');
    }
    buffer.write('>');
    for (final child in element.children) {
      if (child is XmlElement) {
        buffer.write(_serializeElement(
          child,
          depth: depth + 1,
          isRoot: false,
          ids: ids,
          references: references,
          countElement: countElement,
        ));
      } else if (child is XmlText) {
        if (child.value.trim().isNotEmpty) {
          throw const FormatException('Text nodes are not supported by the safe SVG subset.');
        }
      } else {
        throw const FormatException('Unsupported XML node in SVG content.');
      }
    }
    buffer.write('</$name>');
    return buffer.toString();
  }
}

final class _SvgViewBox {
  const _SvgViewBox(this.width, this.height);
  final double width;
  final double height;
}

const _allowedElements = <String>{
  'svg', 'g', 'defs', 'rect', 'circle', 'ellipse', 'line',
  'polyline', 'polygon', 'path', 'linearGradient', 'radialGradient',
  'stop', 'clipPath', 'mask', 'pattern',
};

const _allowedAttributes = <String>{
  'id', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width',
  'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset',
  'stroke-opacity', 'opacity', 'transform', 'clip-path', 'mask',
  'color', 'vector-effect', 'shape-rendering', 'viewBox', 'width', 'height',
  'preserveAspectRatio', 'version', 'x', 'y', 'rx', 'ry', 'cx', 'cy', 'r',
  'x1', 'y1', 'x2', 'y2', 'points', 'd', 'gradientUnits',
  'gradientTransform', 'spreadMethod', 'fx', 'fy', 'fr', 'offset',
  'stop-color', 'stop-opacity', 'clipPathUnits', 'maskUnits',
  'maskContentUnits', 'patternUnits', 'patternContentUnits', 'patternTransform',
};

const _allowedAttributesForElement = <String, Set<String>>{
  'svg': {'viewBox', 'width', 'height', 'preserveAspectRatio', 'version', 'id'},
  'g': {'id', 'transform', 'opacity', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'clip-path', 'mask', 'color'},
  'defs': {'id'},
  'rect': {'id', 'x', 'y', 'width', 'height', 'rx', 'ry', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'circle': {'id', 'cx', 'cy', 'r', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'ellipse': {'id', 'cx', 'cy', 'rx', 'ry', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'line': {'id', 'x1', 'y1', 'x2', 'y2', 'transform', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'polyline': {'id', 'points', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'polygon': {'id', 'points', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity'},
  'path': {'id', 'd', 'transform', 'fill', 'fill-rule', 'fill-opacity', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'stroke-dashoffset', 'stroke-opacity', 'opacity', 'clip-path', 'mask'},
  'linearGradient': {'id', 'x1', 'y1', 'x2', 'y2', 'gradientUnits', 'gradientTransform', 'spreadMethod'},
  'radialGradient': {'id', 'cx', 'cy', 'r', 'fx', 'fy', 'fr', 'gradientUnits', 'gradientTransform', 'spreadMethod'},
  'stop': {'id', 'offset', 'stop-color', 'stop-opacity'},
  'clipPath': {'id', 'clipPathUnits', 'transform'},
  'mask': {'id', 'x', 'y', 'width', 'height', 'maskUnits', 'maskContentUnits'},
  'pattern': {'id', 'x', 'y', 'width', 'height', 'patternUnits', 'patternContentUnits', 'patternTransform'},
};

bool _containsUnsafeValue(String value) {
  final lower = value.toLowerCase();
  if (lower.contains('javascript:') || lower.contains('data:') ||
      lower.contains('http:') || lower.contains('https:') ||
      lower.contains('file:') || lower.contains('@import') ||
      lower.contains('expression(') || lower.contains('url(#')) {
    // Local fragment URLs are validated separately below.
    return lower.contains('javascript:') || lower.contains('data:') ||
        lower.contains('http:') || lower.contains('https:') ||
        lower.contains('file:') || lower.contains('@import') ||
        lower.contains('expression(');
  }
  return false;
}

String _escapeAttribute(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll("'", '&apos;');

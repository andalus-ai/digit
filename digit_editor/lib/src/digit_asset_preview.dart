import 'dart:collection';

import 'package:alhambra_digit_core/digit_core.dart';
import 'package:flutter/material.dart';

/// Host-injected, authorization-aware resolver for an immutable asset rendition.
///
/// Implementations must enforce tenant/workspace access and resolve the exact
/// asset version. Return an ImageProvider backed by an authorized source; do
/// not return an untrusted URL supplied by a layout document.
abstract interface class LayoutAssetPreviewResolver {
  Future<ImageProvider<Object>?> resolve(
    LayoutAssetVersionRef reference, {
    required String variantId,
  });
}

final class _PreviewCacheKey {
  const _PreviewCacheKey(this.reference, this.variantId);

  final LayoutAssetVersionRef reference;
  final String variantId;

  @override
  bool operator ==(Object other) =>
      other is _PreviewCacheKey &&
      other.reference.assetId == reference.assetId &&
      other.reference.version == reference.version &&
      other.variantId == variantId;

  @override
  int get hashCode =>
      Object.hash(reference.assetId, reference.version, variantId);
}

/// Bounded LRU cache for resolved preview providers.
///
/// Cache keys include immutable asset version and rendition ID. Failed
/// resolutions are evicted so a transient authorization/network failure can
/// be retried. The cache owns provider references, not decoded image disposal;
/// Flutter's ImageCache manages decoded image lifecycle.
final class CachingLayoutAssetPreviewResolver
    implements LayoutAssetPreviewResolver {
  CachingLayoutAssetPreviewResolver(
    this.delegate, {
    this.maxEntries = 128,
  }) {
    if (maxEntries <= 0) {
      throw ArgumentError.value(maxEntries, 'maxEntries');
    }
  }

  final LayoutAssetPreviewResolver delegate;
  final int maxEntries;
  final LinkedHashMap<_PreviewCacheKey, Future<ImageProvider<Object>?>> _cache =
      LinkedHashMap();

  @override
  Future<ImageProvider<Object>?> resolve(
    LayoutAssetVersionRef reference, {
    required String variantId,
  }) {
    reference.validated();
    if (variantId.trim().isEmpty) {
      throw ArgumentError.value(variantId, 'variantId');
    }
    final key = _PreviewCacheKey(reference, variantId);
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    late final Future<ImageProvider<Object>?> pending;
    pending = delegate.resolve(reference, variantId: variantId).then(
      (provider) {
        if (provider == null && identical(_cache[key], pending)) {
          _cache.remove(key);
        }
        return provider;
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_cache[key], pending)) _cache.remove(key);
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _cache[key] = pending;
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    return pending;
  }

  /// Invalidates every rendition for one immutable asset version.
  void invalidate(LayoutAssetVersionRef reference) {
    _cache.removeWhere(
      (key, _) =>
          key.reference.assetId == reference.assetId &&
          key.reference.version == reference.version,
    );
  }

  /// Clears all resolved and in-flight provider references.
  void clear() => _cache.clear();

  int get length => _cache.length;
}

/// Responsive, asynchronous asset preview for editor sidebars and palettes.
///
/// This widget resolves one immutable asset version/rendition through a host
/// adapter. It never fetches URLs from document properties or performs
/// authorization itself. The canvas painter remains synchronous; use this
/// widget in Flutter UI surfaces rather than initiating I/O in a painter.
class LayoutAssetPreview extends StatefulWidget {
  const LayoutAssetPreview({
    required this.reference,
    required this.resolver,
    this.variantId = 'editor-preview',
    this.fit = BoxFit.contain,
    this.semanticLabel,
    this.loadingBuilder,
    this.errorBuilder,
    this.backgroundColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    super.key,
  });

  final LayoutAssetVersionRef reference;
  final LayoutAssetPreviewResolver resolver;
  final String variantId;
  final BoxFit fit;
  final String? semanticLabel;
  final WidgetBuilder? loadingBuilder;
  final WidgetBuilder? errorBuilder;
  final Color? backgroundColor;
  final BorderRadius borderRadius;

  @override
  State<LayoutAssetPreview> createState() => _LayoutAssetPreviewState();
}

class _LayoutAssetPreviewState extends State<LayoutAssetPreview> {
  late Future<ImageProvider<Object>?> _provider;

  @override
  void initState() {
    super.initState();
    _provider = _resolve();
  }

  @override
  void didUpdateWidget(covariant LayoutAssetPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference.assetId != widget.reference.assetId ||
        oldWidget.reference.version != widget.reference.version ||
        oldWidget.variantId != widget.variantId ||
        oldWidget.resolver != widget.resolver) {
      _provider = _resolve();
    }
  }

  Future<ImageProvider<Object>?> _resolve() => widget.resolver.resolve(
        widget.reference,
        variantId: widget.variantId,
      );

  Widget _defaultLoading(BuildContext context) => const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );

  Widget _defaultError(BuildContext context) => const Center(
        child: Icon(Icons.broken_image_outlined),
      );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: ColoredBox(
        color: widget.backgroundColor ??
            Theme.of(context).colorScheme.surfaceContainerHighest,
        child: LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
            height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
            child: FutureBuilder<ImageProvider<Object>?>(
              future: _provider,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return (widget.loadingBuilder ?? _defaultLoading)(context);
                }
                final provider = snapshot.data;
                if (snapshot.hasError || provider == null) {
                  return (widget.errorBuilder ?? _defaultError)(context);
                }
                return Image(
                  image: provider,
                  fit: widget.fit,
                  semanticLabel: widget.semanticLabel,
                  errorBuilder: (context, error, stackTrace) =>
                      (widget.errorBuilder ?? _defaultError)(context),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Connection details for a trusted Digit layout backend.
class LayoutBackendConfig {
  LayoutBackendConfig({required Uri baseUrl})
      : baseUrl = _ensureTrailingSlash(_requireHttpScheme(baseUrl));

  final Uri baseUrl;

  static Uri _ensureTrailingSlash(Uri uri) {
    if (uri.path.endsWith('/')) return uri;
    return uri.replace(path: '${uri.path}/');
  }

  static Uri _requireHttpScheme(Uri uri) {
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ArgumentError.value(
        uri,
        'baseUrl',
        'Expected an http(s) URL, got scheme "${uri.scheme}"',
      );
    }
    return uri;
  }
}

/// Preferred Digit-branded alias for the backend configuration contract.
typedef DigitBackendConfig = LayoutBackendConfig;

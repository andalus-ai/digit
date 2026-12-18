/// Connection details for a real layout backend (see `backend/` for the
/// companion Quarkus service). Not used by default anywhere — the Studio
/// runs entirely in-memory until `layoutBackendConfigProvider` is
/// overridden (see `repository_providers.dart`).
class DigitBackendConfig {
  final Uri baseUrl;

  LayoutBackendConfig({required Uri baseUrl}) : baseUrl = _ensureTrailingSlash(_requireHttpScheme(baseUrl));

  // Uri.resolve() drops the base URL's last path segment unless the base
  // itself ends in '/' (standard RFC 3986 relative resolution) —
  // RestLayoutRepository relies on resolve(), so normalizing once here
  // avoids a subtle, silent wrong-URL bug depending on whether whoever
  // constructs this remembered the trailing slash.
  static Uri _ensureTrailingSlash(Uri uri) {
    if (uri.path.endsWith('/')) return uri;
    return uri.replace(path: '${uri.path}/');
  }

  // Fail fast at construction time with a clear message, rather than a
  // confusing failure deep inside http.get.
  static Uri _requireHttpScheme(Uri uri) {
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ArgumentError.value(uri, 'baseUrl', 'Expected an http(s) URL, got scheme "${uri.scheme}"');
    }
    return uri;
  }
}

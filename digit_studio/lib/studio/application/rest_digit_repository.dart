import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/layout_schema.dart';
import 'layout_backend_config.dart';
import 'layout_repository.dart';

/// Real, HTTP-backed [LayoutRepository] for the companion Quarkus service
/// under `backend/`. The wire format for a single layout is exactly the
/// JSON document described by `schema/layout-schema.schema.json` —
/// `LayoutResource` on the Java side stores/returns it verbatim. The typed
/// methods retain the legacy [LayoutSchema] API; paired methods preserve the
/// complete JSON document without narrowing extension fields.
class RestLayoutRepository
    implements LayoutRepository, PairedLayoutRepository {
  final LayoutBackendConfig config;
  final http.Client _client;

  RestLayoutRepository(this.config, {http.Client? client}) : _client = client ?? http.Client();

  @override
  Future<List<LayoutSchema>> listAll() async {
    final response = await _client.get(config.baseUrl);
    if (response.statusCode != 200) {
      throw LayoutRepositoryException('Failed to list layouts: HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded.map((e) => LayoutSchema.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<LayoutSchema?> find(String id) async {
    final json = await findJson(id);
    return json == null
        ? null
        : LayoutSchema.fromJson(json.cast<String, dynamic>());
  }

  /// Reads the full wire document without narrowing it through LayoutSchema.
  @override
  Future<Map<String, Object?>?> findJson(String id) async {
    final response = await _client.get(config.baseUrl.resolve(id));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw LayoutRepositoryException(
        'Failed to load layout "$id": HTTP ${response.statusCode}',
      );
    }
    return (jsonDecode(response.body) as Map).cast<String, Object?>();
  }

  @override
  Future<void> save(LayoutSchema schema) => saveJson(schema.toJson());

  /// Writes the complete paired Studio document verbatim, including unknown
  /// extension fields retained by the adapter sidecar.
  @override
  Future<void> saveJson(Map<String, Object?> document) async {
    final id = document['id'];
    if (id is! String || id.trim().isEmpty) {
      throw ArgumentError.value(id, 'document.id', 'A non-empty ID is required.');
    }
    final response = await _client.put(
      config.baseUrl.resolve(id),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(document),
    );
    if (response.statusCode != 200 && response.statusCode != 201 && response.statusCode != 204) {
      throw LayoutRepositoryException(
        'Failed to save layout "$id": HTTP ${response.statusCode}',
      );
    }
  }

  @override
  Future<void> delete(String id) async {
    final response = await _client.delete(config.baseUrl.resolve(id));
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw LayoutRepositoryException('Failed to delete layout "$id": HTTP ${response.statusCode}');
    }
  }

  /// Releases the underlying HTTP client. Call this when the repository
  /// itself is being disposed (see `repository_providers.dart`'s
  /// `ref.onDispose`).
  void dispose() => _client.close();
}

class LayoutRepositoryException implements Exception {
  final String message;

  const LayoutRepositoryException(this.message);

  @override
  String toString() => 'LayoutRepositoryException: $message';
}

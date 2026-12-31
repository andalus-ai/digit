import 'dart:convert';

import '../domain/layout_schema.dart';

/// Persistence boundary for saved layouts. `StudioController` depends only
/// on this abstraction (via `repository_providers.dart`) — never on a
/// concrete implementation — so swapping in-memory storage for a real
/// backend is a one-line provider override, not a controller change.
abstract interface class LayoutRepository {
  Future<List<LayoutSchema>> listAll();
  Future<LayoutSchema?> find(String id);
  Future<void> save(LayoutSchema schema);
  Future<void> delete(String id);
}

/// Optional lossless JSON capability for repositories that preserve Studio
/// sidecar metadata and extension fields. The paired editor must not silently
/// round-trip through LayoutSchema because that model intentionally narrows
/// the wire document.
abstract interface class PairedLayoutRepository {
  Future<Map<String, Object?>?> findJson(String id);
  Future<void> saveJson(Map<String, Object?> document);
}

/// Separate persistence contract for the opt-in spatial v2 bundle.
///
/// Spatial v2 is stored independently from legacy planar layouts so a host
/// cannot accidentally overwrite a v1 document with a v2 envelope (or vice
/// versa). Implementations must preserve the supplied JSON object losslessly.
abstract interface class SpatialLayoutRepository {
  Future<Map<String, Object?>?> findSpatialJson(String id);
  Future<void> saveSpatialJson(Map<String, Object?> document);
  Future<void> deleteSpatial(String id);
}

/// Default repository: keeps saved layouts in memory for the lifetime of
/// the app. This is what makes `flutter run` work with zero setup; swap in
/// `RestLayoutRepository` (see `rest_layout_repository.dart`) to persist
/// against a real backend instead.
class InMemoryLayoutRepository
    implements LayoutRepository, PairedLayoutRepository, SpatialLayoutRepository {
  final Map<String, Map<String, Object?>> _store = {};
  final Map<String, Map<String, Object?>> _spatialStore = {};

  Map<String, Object?> _copyJson(Map<String, Object?> value) =>
      (jsonDecode(jsonEncode(value)) as Map).cast<String, Object?>();

  @override
  Future<List<LayoutSchema>> listAll() async => _store.values
      .map((json) => LayoutSchema.fromJson(_copyJson(json).cast<String, dynamic>()))
      .toList(growable: false);

  @override
  Future<LayoutSchema?> find(String id) async {
    final json = await findJson(id);
    return json == null
        ? null
        : LayoutSchema.fromJson(json.cast<String, dynamic>());
  }

  @override
  Future<Map<String, Object?>?> findJson(String id) async {
    final json = _store[id];
    return json == null ? null : _copyJson(json);
  }

  @override
  Future<void> save(LayoutSchema schema) => saveJson(schema.toJson());

  @override
  Future<void> saveJson(Map<String, Object?> document) async {
    final id = document['id'];
    if (id is! String || id.trim().isEmpty) {
      throw ArgumentError.value(id, 'document.id', 'A non-empty ID is required.');
    }
    _store[id] = _copyJson(document);
  }

  @override
  Future<Map<String, Object?>?> findSpatialJson(String id) async {
    final json = _spatialStore[id];
    return json == null ? null : _copyJson(json);
  }

  @override
  Future<void> saveSpatialJson(Map<String, Object?> document) async {
    final id = document['documentId'];
    if (id is! String || id.trim().isEmpty) {
      throw ArgumentError.value(
        id,
        'document.documentId',
        'A non-empty spatial document ID is required.',
      );
    }
    _spatialStore[id] = _copyJson(document);
  }

  @override
  Future<void> delete(String id) async => _store.remove(id);

  @override
  Future<void> deleteSpatial(String id) async => _spatialStore.remove(id);
}

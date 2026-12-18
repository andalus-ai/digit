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

/// Default repository: keeps saved layouts in memory for the lifetime of
/// the app. This is what makes `flutter run` work with zero setup; swap in
/// `RestLayoutRepository` (see `rest_layout_repository.dart`) to persist
/// against a real backend instead.
class InMemoryLayoutRepository implements LayoutRepository {
  final Map<String, LayoutSchema> _store = {};

  @override
  Future<List<LayoutSchema>> listAll() async => _store.values.toList(growable: false);

  @override
  Future<LayoutSchema?> find(String id) async => _store[id];

  @override
  Future<void> save(LayoutSchema schema) async => _store[schema.id] = schema;

  @override
  Future<void> delete(String id) async => _store.remove(id);
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/digit_schema.dart';
import 'digit_backend_config.dart';
import 'digit_repository.dart';
import 'rest_digit_repository.dart';

/// `null` by default → the Studio's "Save"/"Open" persistence runs
/// entirely in-memory with no backend, which is what keeps `flutter run`
/// working with zero setup. Override this from app startup to point the
/// Studio at the companion Quarkus backend (see `backend/`) without
/// changing anything else in the Studio:
///
/// ```dart
/// runApp(ProviderScope(
///   overrides: [
///     layoutBackendConfigProvider.overrideWithValue(
///       LayoutBackendConfig(baseUrl: Uri.parse('https://your-backend.example.com/api/layouts/')),
///     ),
///   ],
///   child: const DigitalTwinStudioApp(),
/// ));
/// ```
final layoutBackendConfigProvider = Provider<LayoutBackendConfig?>((ref) => null);

final layoutRepositoryProvider = Provider<LayoutRepository>((ref) {
  final backend = ref.watch(layoutBackendConfigProvider);
  if (backend != null) {
    final repository = RestLayoutRepository(backend);
    ref.onDispose(repository.dispose);
    return repository;
  }
  return InMemoryLayoutRepository();
});

/// The list shown in "Open saved layout". Refreshed via
/// `ref.invalidate(savedLayoutsProvider)` whenever `StudioController`
/// saves/deletes a layout.
final savedLayoutsProvider = FutureProvider<List<LayoutSchema>>((ref) {
  final repository = ref.watch(layoutRepositoryProvider);
  return repository.listAll();
});


/// Lossless persistence capability used by the paired Studio editor.
/// Built-in in-memory and REST repositories implement this alongside the
/// legacy typed [LayoutRepository] API.
final pairedLayoutRepositoryProvider = Provider<PairedLayoutRepository>((ref) {
  final repository = ref.watch(layoutRepositoryProvider);
  if (repository is PairedLayoutRepository) {
    return repository as PairedLayoutRepository;
  }
  throw StateError(
    'The configured LayoutRepository does not support paired JSON persistence.',
  );
});

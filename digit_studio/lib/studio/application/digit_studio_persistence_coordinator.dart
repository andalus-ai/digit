import 'digit_repository.dart';
import 'digit_studio_host_controller.dart';

/// Serializes paired Studio persistence operations for one active host.
///
/// Captures are taken when a queued save begins, not when it is requested.
/// This ensures a save queued behind a load writes the newly loaded document,
/// and a save queued behind another save observes the latest host revision.
final class DigitStudioPersistenceCoordinator {
  DigitStudioPersistenceCoordinator({
    required this.host,
    required this.repository,
  });

  final DigitStudioHostController host;
  final PairedLayoutRepository repository;

  Future<void> _operationTail = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _operationTail.then((_) => operation());
    _operationTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Saves the complete paired document. Returns false if the host changed
  /// after the captured snapshot was written, leaving the editor dirty.
  Future<bool> save() => _enqueue(() async {
        final capture = host.captureSave();
        await repository.saveJson(capture.toJson());
        return host.markSaved(capture);
      });

  /// Loads a complete paired document and atomically replaces the host.
  /// Returns false when no document with [id] exists.
  Future<bool> load(String id) => _enqueue(() async {
        final json = await repository.findJson(id);
        if (json == null) return false;
        host.replaceJson(json);
        return true;
      });
}

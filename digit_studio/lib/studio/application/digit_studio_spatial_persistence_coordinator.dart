import 'dart:convert';

import 'package:alhambra_digit_core/digit_core.dart';

import 'digit_repository.dart';
import 'digit_studio_spatial_session.dart';

const digitStudioSpatialBundleSchema = 'alhambra.digit.studio-spatial-bundle';
const digitStudioSpatialBundleSchemaVersion = 1;

/// Serializes opt-in spatial v2 persistence without sharing the legacy v1 key
/// space or narrowing either artifact through [LayoutSchema].
///
/// The repository stores one versioned bundle containing the canonical Core
/// document and its Studio sidecar. Runtime status is intentionally absent;
/// it belongs to a separate runtime-state repository/projection.
final class DigitStudioSpatialPersistenceCoordinator {
  DigitStudioSpatialPersistenceCoordinator({
    required DigitStudioSpatialEditorSession session,
    required this.repository,
  }) : _session = session;

  final SpatialLayoutRepository repository;
  DigitStudioSpatialEditorSession _session;
  Future<void> _operationTail = Future<void>.value();

  int _generation = 0;
  String? _savedDocumentId;
  int? _savedRevision;

  DigitStudioSpatialEditorSession get session => _session;
  DigitStudioSpatialSnapshot get snapshot => _session.snapshot;
  int get revision => _session.revision;

  bool get isDirty =>
      _savedDocumentId != _session.document.id ||
      _savedRevision != _session.revision;

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _operationTail.then((_) => operation());
    _operationTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Saves one exact document+sidecar generation.
  ///
  /// Returns false if the active session changed while the repository write
  /// was in flight. The persisted capture remains valid, but the newer editor
  /// state remains dirty and must be saved separately.
  Future<bool> save() => _enqueue(() async {
        final capturedSession = _session;
        final capturedGeneration = _generation;
        final capturedRevision = capturedSession.revision;
        final capturedSnapshot = capturedSession.snapshot;
        final bundle = _encodeBundle(capturedSnapshot);
        await repository.saveSpatialJson(bundle);
        if (!identical(capturedSession, _session) ||
            capturedGeneration != _generation ||
            capturedRevision != _session.revision) {
          return false;
        }
        _savedDocumentId = capturedSnapshot.document.id;
        _savedRevision = capturedRevision;
        return true;
      });

  /// Loads and validates the complete bundle before replacing the active
  /// session. A missing ID returns false and leaves the current session intact.
  Future<bool> load(String id) => _enqueue(() async {
        if (id.trim().isEmpty) {
          throw ArgumentError.value(id, 'id', 'A non-empty ID is required.');
        }
        final json = await repository.findSpatialJson(id);
        if (json == null) return false;
        final decoded = _decodeBundle(json);
        if (decoded.document.id != id) {
          throw const FormatException(
            'Spatial bundle document ID does not match its repository key.',
          );
        }
        final replacement = DigitStudioSpatialEditorSession.open(decoded);
        _session = replacement;
        _generation++;
        _savedDocumentId = replacement.document.id;
        _savedRevision = replacement.revision;
        return true;
      });

  static Map<String, Object?> _encodeBundle(
    DigitStudioSpatialSnapshot snapshot,
  ) =>
      {
        'schema': digitStudioSpatialBundleSchema,
        'schemaVersion': digitStudioSpatialBundleSchemaVersion,
        'documentId': snapshot.document.id,
        'spatialDocument': DigitSpatialDocumentCodec.encode(snapshot.document),
        'studioSidecar': DigitStudioSpatialSidecarCodec.encode(snapshot),
      };

  static DigitStudioSpatialSnapshot _decodeBundle(
    Map<String, Object?> source,
  ) {
    if (source['schema'] != digitStudioSpatialBundleSchema) {
      throw FormatException(
        'Expected spatial Studio bundle schema $digitStudioSpatialBundleSchema.',
      );
    }
    if (source['schemaVersion'] != digitStudioSpatialBundleSchemaVersion) {
      throw UnsupportedError(
        'Unsupported spatial Studio bundle version: ${source['schemaVersion']}',
      );
    }
    final documentId = source['documentId'];
    final rawDocument = source['spatialDocument'];
    final rawSidecar = source['studioSidecar'];
    if (documentId is! String || rawDocument is! Map || rawSidecar is! Map) {
      throw const FormatException('Spatial Studio bundle is incomplete.');
    }
    final document = DigitSpatialDocumentCodec.decode(
      _stringObjectMap(rawDocument),
    );
    if (document.id != documentId) {
      throw const FormatException(
        'Spatial Studio bundle document identity is inconsistent.',
      );
    }
    return DigitStudioSpatialSidecarCodec.decode(
      _stringObjectMap(rawSidecar),
      document: document,
    );
  }

  static Map<String, Object?> _stringObjectMap(Map source) {
    final result = <String, Object?>{};
    for (final entry in source.entries) {
      if (entry.key is! String) {
        throw const FormatException('Spatial bundle JSON keys must be strings.');
      }
      result[entry.key as String] = entry.value;
    }
    // Detach nested JSON values from a caller-owned mutable map.
    return (jsonDecode(jsonEncode(result)) as Map).cast<String, Object?>();
  }
}

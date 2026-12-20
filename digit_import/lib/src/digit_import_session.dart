import 'package:alhambra_layout_archive/layout_archive.dart';

enum LayoutImportState { inspected, staged, resolved, validated, committed, cancelled, failed }
enum LayoutImportConflictPolicy { keepExisting, replaceExisting, keepBoth }

final class LayoutImportConflict {
  const LayoutImportConflict({
    required this.id,
    required this.importedAssetId,
    required this.existingAssetId,
    required this.reason,
    this.importedSha256,
    this.existingSha256,
  });
  final String id;
  final String importedAssetId;
  final String existingAssetId;
  final String reason;
  final String? importedSha256;
  final String? existingSha256;
}

final class LayoutImportConflictResolution {
  const LayoutImportConflictResolution({
    required this.conflictId,
    required this.policy,
    this.newAssetId,
  }) : assert(policy != LayoutImportConflictPolicy.keepBoth || newAssetId != null);
  final String conflictId;
  final LayoutImportConflictPolicy policy;
  /// Required for keepBoth; must be a new, host-approved stable asset ID.
  final String? newAssetId;
}

final class LayoutImportValidation {
  LayoutImportValidation({required Iterable<String> errors, Iterable<String> warnings = const []})
      : errors = List.unmodifiable(errors), warnings = List.unmodifiable(warnings);
  final List<String> errors;
  final List<String> warnings;
  bool get isValid => errors.isEmpty;
}

final class LayoutImportCommitReceipt {
  const LayoutImportCommitReceipt({required this.activationId, required this.activatedAt});
  final String activationId;
  final DateTime activatedAt;
}

/// Host implementations own quarantine storage, conflict discovery,
/// authorization, tenant scope, reference rewriting, validation, transactions,
/// idempotency and cleanup. Stage and activate must be idempotent by session ID.
abstract interface class LayoutImportHost {
  Future<LayoutImportStagedData> stage({
    required String sessionId,
    required LayoutArchiveImportPreview preview,
  });
  Future<LayoutImportValidation> validate({
    required String sessionId,
    required String stageToken,
    required List<LayoutImportConflictResolution> resolutions,
  });
  Future<LayoutImportCommitReceipt> activate({
    required String sessionId,
    required String stageToken,
    required List<LayoutImportConflictResolution> resolutions,
  });
  /// Releases staged resources; must be safe to call repeatedly.
  Future<void> rollback({required String sessionId, required String stageToken});
}

final class LayoutImportStagedData {
  LayoutImportStagedData({required this.stageToken, required Iterable<LayoutImportConflict> conflicts})
      : conflicts = List.unmodifiable(conflicts) {
    if (stageToken.trim().isEmpty) throw ArgumentError.value(stageToken, 'stageToken', 'Must not be blank.');
    final ids = this.conflicts.map((conflict) => conflict.id).toSet();
    if (ids.length != this.conflicts.length ||
        this.conflicts.any((c) => c.id.trim().isEmpty || c.importedAssetId.trim().isEmpty || c.existingAssetId.trim().isEmpty)) {
      throw ArgumentError('Conflict IDs and asset IDs must be nonblank and unique.');
    }
  }
  final String stageToken;
  final List<LayoutImportConflict> conflicts;
}

/// Explicit inspect -> stage -> resolve -> validate -> activate lifecycle.
/// No filesystem, storage, database, network or domain mutation is performed here.
final class LayoutImportSession {
  LayoutImportSession({required this.sessionId, required this.preview, required this.host}) {
    if (sessionId.trim().isEmpty) throw ArgumentError.value(sessionId, 'sessionId', 'Must not be blank.');
  }
  final String sessionId;
  final LayoutArchiveImportPreview preview;
  final LayoutImportHost host;
  LayoutImportState _state = LayoutImportState.inspected;
  LayoutImportStagedData? _staged;
  LayoutImportValidation? _validation;
  LayoutImportCommitReceipt? _receipt;
  final Map<String, LayoutImportConflictResolution> _resolutions = {};

  LayoutImportState get state => _state;
  List<LayoutImportConflict> get conflicts => _staged?.conflicts ?? const [];
  List<LayoutImportConflictResolution> get resolutions => List.unmodifiable(_resolutions.values);
  LayoutImportValidation? get validation => _validation;
  LayoutImportCommitReceipt? get receipt => _receipt;

  Future<void> stage() async {
    if ({LayoutImportState.staged, LayoutImportState.resolved, LayoutImportState.validated}.contains(_state)) return;
    _requireState(LayoutImportState.inspected);
    try {
      _staged = await host.stage(sessionId: sessionId, preview: preview);
      _state = LayoutImportState.staged;
    } catch (_) {
      _state = LayoutImportState.failed;
      rethrow;
    }
  }

  void resolve(LayoutImportConflictResolution resolution) {
    _requireOneOf({LayoutImportState.staged, LayoutImportState.resolved});
    final matches = conflicts.where((item) => item.id == resolution.conflictId);
    if (matches.isEmpty) throw ArgumentError('Unknown import conflict: ${resolution.conflictId}');
    final conflict = matches.first;
    if (resolution.policy == LayoutImportConflictPolicy.keepBoth &&
        (resolution.newAssetId == null || resolution.newAssetId!.trim().isEmpty ||
         resolution.newAssetId == conflict.importedAssetId || resolution.newAssetId == conflict.existingAssetId)) {
      throw ArgumentError('keepBoth requires a distinct, nonblank new asset ID.');
    }
    _resolutions[resolution.conflictId] = resolution;
    _validation = null;
    _state = LayoutImportState.resolved;
  }

  Future<LayoutImportValidation> validate() async {
    _requireOneOf({LayoutImportState.staged, LayoutImportState.resolved});
    final unresolved = conflicts.where((c) => !_resolutions.containsKey(c.id)).map((c) => c.id).toList();
    if (unresolved.isNotEmpty) throw StateError('Resolve every conflict before validation: ${unresolved.join(', ')}');
    try {
      final result = await host.validate(sessionId: sessionId, stageToken: _staged!.stageToken, resolutions: resolutions);
      _validation = result;
      _state = result.isValid ? LayoutImportState.validated : LayoutImportState.resolved;
      return result;
    } catch (_) {
      // Preserve the staged state so callers can retry validation or cancel.
      rethrow;
    }
  }

  Future<LayoutImportCommitReceipt> commit() async {
    _requireState(LayoutImportState.validated);
    if (_validation?.isValid != true) throw StateError('A successful validation is required before activation.');
    try {
      _receipt = await host.activate(sessionId: sessionId, stageToken: _staged!.stageToken, resolutions: resolutions);
      _state = LayoutImportState.committed;
      return _receipt!;
    } catch (_) {
      // Keep stage available for explicit retry or cancellation. Host activation must be atomic.
      rethrow;
    }
  }

  Future<void> cancel() async {
    _requireOneOf({LayoutImportState.staged, LayoutImportState.resolved, LayoutImportState.validated});
    try {
      await host.rollback(sessionId: sessionId, stageToken: _staged!.stageToken);
      _state = LayoutImportState.cancelled;
    } catch (_) {
      _state = LayoutImportState.failed;
      rethrow;
    }
  }

  void _requireState(LayoutImportState expected) {
    if (_state != expected) throw StateError('Expected state $expected, found $_state.');
  }
  void _requireOneOf(Set<LayoutImportState> allowed) {
    if (!allowed.contains(_state)) throw StateError('Operation is not valid while import is $_state.');
  }
}

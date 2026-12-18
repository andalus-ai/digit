import 'package:alhambra_layout_core/layout_core.dart';

enum LayoutAssetProcessingPurpose {
  thumbnail,
  preview,
  optimizedImage,
  sanitizedVector,
  shapePreview,
  texture,
  model3dPreview,
  model3dLod,
}

enum LayoutAssetProcessingStatus { queued, running, succeeded, failed, cancelled }

/// A deterministic, host-interpreted processing profile.
final class LayoutAssetProcessingProfile {
  const LayoutAssetProcessingProfile({
    required this.id,
    required this.version,
    required this.purposes,
    this.maxOutputBytes = 32 * 1024 * 1024,
    this.maxDimension = 4096,
  });

  final String id;
  final int version;
  final Set<LayoutAssetProcessingPurpose> purposes;
  final int maxOutputBytes;
  final int maxDimension;

  void validate() {
    if (id.trim().isEmpty || version <= 0 || purposes.isEmpty ||
        maxOutputBytes <= 0 || maxDimension <= 0) {
      throw ArgumentError('Processing profile identity, purposes and limits must be valid.');
    }
  }
}

/// Immutable description of one generated derivative. It never contains bytes
/// or a storage location; the host stores and resolves the rendition.
final class LayoutAssetRendition {
  const LayoutAssetRendition({
    required this.id,
    required this.source,
    required this.purpose,
    required this.mimeType,
    required this.byteLength,
    required this.sha256,
    required this.profileId,
    required this.profileVersion,
    required this.createdAtUtc,
    this.width,
    this.height,
  });

  final String id;
  final LayoutAssetVersionRef source;
  final LayoutAssetProcessingPurpose purpose;
  final String mimeType;
  final int byteLength;
  final String sha256;
  final String profileId;
  final int profileVersion;
  final DateTime createdAtUtc;
  final int? width;
  final int? height;

  void validate({required LayoutAssetProcessingProfile profile}) {
    source.validated();
    if (id.trim().isEmpty || mimeType.trim().isEmpty || byteLength < 0 ||
        byteLength > profile.maxOutputBytes ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256) ||
        profileId != profile.id || profileVersion != profile.version ||
        !profile.purposes.contains(purpose)) {
      throw ArgumentError('Rendition metadata does not satisfy its processing profile.');
    }
    if ((width == null) != (height == null) ||
        (width != null && (width! <= 0 || height! <= 0 ||
            width! > profile.maxDimension || height! > profile.maxDimension))) {
      throw ArgumentError('Rendition dimensions are invalid or exceed profile limits.');
    }
  }
}

/// An immutable processing request and its state. Hosts persist snapshots and
/// coordinate workers; this type performs no scheduling or I/O.
final class LayoutAssetProcessingJob {
  LayoutAssetProcessingJob({
    required this.id,
    required this.source,
    required this.profile,
    required this.idempotencyKey,
    this.status = LayoutAssetProcessingStatus.queued,
    this.attempt = 0,
    this.maxAttempts = 3,
    this.cancelRequested = false,
    this.createdAtUtc,
    this.startedAtUtc,
    this.finishedAtUtc,
    this.failureCode,
    this.failureMessage,
    this.retryableFailure = false,
    Iterable<LayoutAssetRendition> renditions = const [],
  }) : renditions = List.unmodifiable(renditions) {
    validate();
  }

  final String id;
  final LayoutAssetVersionRef source;
  final LayoutAssetProcessingProfile profile;
  final String idempotencyKey;
  final LayoutAssetProcessingStatus status;
  final int attempt;
  final int maxAttempts;
  final bool cancelRequested;
  final DateTime? createdAtUtc;
  final DateTime? startedAtUtc;
  final DateTime? finishedAtUtc;
  final String? failureCode;
  final String? failureMessage;
  final bool retryableFailure;
  final List<LayoutAssetRendition> renditions;

  bool get canRetry => status == LayoutAssetProcessingStatus.failed &&
      retryableFailure && attempt < maxAttempts;

  LayoutAssetProcessingJob validate() {
    source.validated();
    profile.validate();
    if (id.trim().isEmpty || idempotencyKey.trim().isEmpty ||
        attempt < 0 || maxAttempts <= 0 || attempt > maxAttempts) {
      throw ArgumentError('Job identity, idempotency and attempt limits are invalid.');
    }
    if (status == LayoutAssetProcessingStatus.queued && (startedAtUtc != null || finishedAtUtc != null)) {
      throw ArgumentError('Queued jobs cannot have start or finish timestamps.');
    }
    if (status == LayoutAssetProcessingStatus.running && (attempt == 0 || startedAtUtc == null || finishedAtUtc != null)) {
      throw ArgumentError('Running jobs require an attempt and start timestamp only.');
    }
    if ((status == LayoutAssetProcessingStatus.succeeded ||
        status == LayoutAssetProcessingStatus.failed ||
        status == LayoutAssetProcessingStatus.cancelled) && finishedAtUtc == null) {
      throw ArgumentError('Terminal jobs require a finish timestamp.');
    }
    if (status == LayoutAssetProcessingStatus.succeeded && renditions.isEmpty) {
      throw ArgumentError('Successful processing must produce at least one rendition.');
    }
    if (status != LayoutAssetProcessingStatus.succeeded && renditions.isNotEmpty) {
      throw ArgumentError('Only successful jobs may publish renditions.');
    }
    if (status == LayoutAssetProcessingStatus.failed && (failureCode == null || failureCode!.trim().isEmpty)) {
      throw ArgumentError('Failed jobs require a stable failure code.');
    }
    if (status != LayoutAssetProcessingStatus.failed && (failureCode != null || failureMessage != null || retryableFailure)) {
      throw ArgumentError('Failure details are valid only for failed jobs.');
    }
    final renditionIds = <String>{};
    for (final rendition in renditions) {
      rendition.validate(profile: profile);
      if (rendition.source.assetId != source.assetId ||
          rendition.source.version != source.version ||
          !renditionIds.add(rendition.id)) {
        throw ArgumentError('Renditions must be unique and pinned to this exact source version.');
      }
    }
    return this;
  }

  LayoutAssetProcessingJob start(DateTime atUtc) {
    if (status != LayoutAssetProcessingStatus.queued || cancelRequested || attempt >= maxAttempts) {
      throw StateError('Only eligible queued jobs can start.');
    }
    return _copy(status: LayoutAssetProcessingStatus.running, attempt: attempt + 1,
        startedAtUtc: atUtc.toUtc(), finishedAtUtc: null);
  }

  LayoutAssetProcessingJob requestCancellation({DateTime? atUtc}) {
    if (status == LayoutAssetProcessingStatus.queued) {
      return _copy(status: LayoutAssetProcessingStatus.cancelled,
          cancelRequested: true, finishedAtUtc: (atUtc ?? DateTime.now()).toUtc());
    }
    if (status == LayoutAssetProcessingStatus.running) {
      return _copy(cancelRequested: true);
    }
    throw StateError('A terminal job cannot be cancelled.');
  }

  LayoutAssetProcessingJob cancel(DateTime atUtc) {
    if (status != LayoutAssetProcessingStatus.running || !cancelRequested) {
      throw StateError('Only a running job with cancellation requested can finish as cancelled.');
    }
    return _copy(status: LayoutAssetProcessingStatus.cancelled, finishedAtUtc: atUtc.toUtc());
  }

  LayoutAssetProcessingJob succeed(Iterable<LayoutAssetRendition> outputs, DateTime atUtc) {
    if (status != LayoutAssetProcessingStatus.running || cancelRequested) {
      throw StateError('Only a non-cancelling running job can succeed.');
    }
    return _copy(status: LayoutAssetProcessingStatus.succeeded,
        renditions: outputs, finishedAtUtc: atUtc.toUtc());
  }

  LayoutAssetProcessingJob fail({
    required String code,
    String? message,
    required bool retryable,
    required DateTime atUtc,
  }) {
    if (status != LayoutAssetProcessingStatus.running) {
      throw StateError('Only running jobs can fail.');
    }
    return _copy(status: LayoutAssetProcessingStatus.failed,
        failureCode: code, failureMessage: message, retryableFailure: retryable,
        finishedAtUtc: atUtc.toUtc());
  }

  LayoutAssetProcessingJob retry() {
    if (!canRetry) throw StateError('This failed job is not eligible for retry.');
    return LayoutAssetProcessingJob(
      id: id,
      source: source,
      profile: profile,
      idempotencyKey: idempotencyKey,
      status: LayoutAssetProcessingStatus.queued,
      attempt: attempt,
      maxAttempts: maxAttempts,
      cancelRequested: false,
      createdAtUtc: createdAtUtc,
    );
  }

  LayoutAssetProcessingJob _copy({
    LayoutAssetProcessingStatus? status,
    int? attempt,
    bool? cancelRequested,
    DateTime? startedAtUtc,
    DateTime? finishedAtUtc,
    String? failureCode,
    String? failureMessage,
    bool? retryableFailure,
    Iterable<LayoutAssetRendition>? renditions,
  }) => LayoutAssetProcessingJob(
    id: id,
    source: source,
    profile: profile,
    idempotencyKey: idempotencyKey,
    status: status ?? this.status,
    attempt: attempt ?? this.attempt,
    maxAttempts: maxAttempts,
    cancelRequested: cancelRequested ?? this.cancelRequested,
    createdAtUtc: createdAtUtc,
    startedAtUtc: startedAtUtc,
    finishedAtUtc: finishedAtUtc,
    failureCode: failureCode,
    failureMessage: failureMessage,
    retryableFailure: retryableFailure ?? this.retryableFailure,
    renditions: renditions ?? this.renditions,
  );
}

/// Host adapter contract. Implementations must safely decode and store output.
abstract interface class LayoutAssetProcessor {
  Future<List<LayoutAssetRendition>> process({
    required LayoutAssetVersionRef source,
    required LayoutAssetProcessingProfile profile,
    required bool Function() isCancellationRequested,
  });
}

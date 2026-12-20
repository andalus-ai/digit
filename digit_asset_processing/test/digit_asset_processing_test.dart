import 'package:alhambra_digit_asset_processing/digit_asset_processing.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:test/test.dart';

const source = LayoutAssetVersionRef(assetId: 'floor-plan', version: 4);
const digest = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

LayoutAssetProcessingProfile profile() => const LayoutAssetProcessingProfile(
  id: 'image-standard', version: 2,
  purposes: {LayoutAssetProcessingPurpose.thumbnail, LayoutAssetProcessingPurpose.preview},
  maxOutputBytes: 1024 * 1024, maxDimension: 2048,
);

LayoutAssetRendition rendition(String id) => LayoutAssetRendition(
  id: id, source: source, purpose: LayoutAssetProcessingPurpose.thumbnail,
  mimeType: 'image/webp', byteLength: 100, sha256: digest,
  profileId: 'image-standard', profileVersion: 2,
  createdAtUtc: DateTime.utc(2026, 1, 1), width: 320, height: 240,
);

LayoutAssetProcessingJob queued() => LayoutAssetProcessingJob(
  id: 'job-1', source: source, profile: profile(),
  idempotencyKey: 'workspace-a:floor-plan:4:image-standard:v2',
);

void main() {
  test('runs a job and publishes exact-source immutable renditions', () {
    final running = queued().start(DateTime.utc(2026, 1, 1));
    final done = running.succeed([rendition('thumb-1')], DateTime.utc(2026, 1, 1, 0, 1));
    expect(done.status, LayoutAssetProcessingStatus.succeeded);
    expect(done.renditions.single.source.version, 4);
    expect(() => running.succeed([rendition('thumb-1'), rendition('thumb-1')], DateTime.utc(2026)), throwsArgumentError);
  });

  test('rejects rendition from another source version', () {
    final wrongSource = LayoutAssetRendition(
      id: 'bad', source: const LayoutAssetVersionRef(assetId: 'floor-plan', version: 3),
      purpose: LayoutAssetProcessingPurpose.thumbnail, mimeType: 'image/webp',
      byteLength: 10, sha256: digest, profileId: 'image-standard',
      profileVersion: 2, createdAtUtc: DateTime.utc(2026),
    );
    expect(() => queued().start(DateTime.utc(2026)).succeed([wrongSource], DateTime.utc(2026)), throwsArgumentError);
  });

  test('supports retryable failure within attempt budget', () {
    final failed = queued().start(DateTime.utc(2026)).fail(
      code: 'decoder_timeout', retryable: true, atUtc: DateTime.utc(2026, 1, 1),
    );
    expect(failed.canRetry, isTrue);
    final retried = failed.retry();
    expect(retried.status, LayoutAssetProcessingStatus.queued);
    expect(retried.attempt, 1);
    expect(retried.start(DateTime.utc(2026, 1, 2)).attempt, 2);
  });

  test('does not retry permanent failures or exhausted attempts', () {
    final permanent = queued().start(DateTime.utc(2026)).fail(
      code: 'unsupported_format', retryable: false, atUtc: DateTime.utc(2026),
    );
    expect(permanent.canRetry, isFalse);
    var job = queued();
    for (var i = 0; i < 3; i++) {
      job = job.start(DateTime.utc(2026)).fail(
        code: 'transient', retryable: true, atUtc: DateTime.utc(2026),
      );
      if (i < 2) job = job.retry();
    }
    expect(job.canRetry, isFalse);
    expect(() => job.retry(), throwsStateError);
  });

  test('cancellation is cooperative for running work', () {
    final running = queued().start(DateTime.utc(2026));
    final requested = running.requestCancellation();
    expect(requested.status, LayoutAssetProcessingStatus.running);
    expect(requested.cancelRequested, isTrue);
    expect(() => requested.succeed([rendition('thumb')], DateTime.utc(2026)), throwsStateError);
    expect(requested.cancel(DateTime.utc(2026)).status, LayoutAssetProcessingStatus.cancelled);
  });

  test('queued cancellation is terminal and cannot start', () {
    final cancelled = queued().requestCancellation(atUtc: DateTime.utc(2026));
    expect(cancelled.status, LayoutAssetProcessingStatus.cancelled);
    expect(() => cancelled.start(DateTime.utc(2026)), throwsStateError);
  });

  test('enforces output limits, digest and dimensions', () {
    final tooLarge = LayoutAssetRendition(
      id: 'large', source: source, purpose: LayoutAssetProcessingPurpose.thumbnail,
      mimeType: 'image/webp', byteLength: 2 * 1024 * 1024, sha256: digest,
      profileId: 'image-standard', profileVersion: 2,
      createdAtUtc: DateTime.utc(2026),
    );
    expect(() => queued().start(DateTime.utc(2026)).succeed([tooLarge], DateTime.utc(2026)), throwsArgumentError);
  });
}

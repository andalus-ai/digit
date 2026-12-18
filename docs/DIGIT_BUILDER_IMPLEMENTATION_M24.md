# Layout Builder M24 — Asset processing and rendition pipeline

## Package boundary

Add optional pure-Dart package modules/tools/digit_asset_processing
(alhambra_digit_asset_processing), depending only on digit_core. It defines
processing profiles, immutable rendition metadata, a job state machine and a
host processor interface. It does not implement codecs, storage, workers,
network access or scheduling.

## Processing purposes

Profiles may request raster thumbnails/previews/optimized images, sanitized
vector output, custom-shape previews, textures, 3D model previews and future
level-of-detail derivatives. Purpose is metadata, not a promise that a codec or
renderer is bundled. Actual adapters are selected by the host.

## Invariants

- Every job pins one immutable source asset ID/version and one immutable
  processing profile ID/version.
- Every rendition is pinned to that exact source version and profile version.
  Reprocessing under a changed profile produces new rendition identities.
- Published rendition bytes are immutable. The host verifies byte length and
  SHA-256 before atomically publishing metadata.
- Job lifecycle is queued -> running -> succeeded/failed/cancelled. Retry is
  allowed only for retryable failures within the configured attempt budget.
- Cancellation is cooperative for running work. A processor checks the host
  cancellation signal and the host records the terminal cancellation.
- Idempotency-key uniqueness, leases, bounded concurrency, retry backoff and
  dead-letter handling are durable host responsibilities.
- Rendition metadata never contains bytes, paths, URLs, credentials or storage
  keys. A digest does not authorize cross-tenant visibility or deduplication.

## Security and host responsibilities

Hosts own MIME/signature inspection, malware scanning, authorized source
resolution, safe decoding, SVG sanitization, custom shape validation,
texture/model parsing, output encoding, hashing and storage. Untrusted parsing
must run in bounded workers or isolated processes, never on latency-sensitive
UI isolates. Enforce upload, decompression, pixel, CPU, memory, parser and
output-size limits. SVG processing must disable scripts and external resource
loading. 3D processing must use hardened parsers and bounded resource budgets.

The package does not select image codecs, SVG engines, shape renderers or 3D
engines. It defines contracts that optional host adapters implement. No
production asset consumer is migrated in M24.

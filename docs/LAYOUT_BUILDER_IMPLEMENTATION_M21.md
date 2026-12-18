# Layout Builder M21 — ZIP Archive Adapter

## Goal

Turn the M20 portable package into a real ZIP byte stream while keeping archive
I/O and compression dependencies out of pure-Dart `digit_core`.

## Delivered

- New optional pure-Dart package: `modules/tools/digit_archive`.
- Package name: `alhambra_digit_archive`.
- Uses `archive: ^4.7.1` and a path dependency on `digit_core`.
- Adds `LayoutZipArchiveCodec` with in-memory ZIP encode/decode.
- Adds deterministic entry naming:
  - `layout/package.json` for the M20 JSON index.
  - `layout/assets/<base64url-utf8-asset-id>.bin` for binary assets.
- Uses encoded stable asset IDs, never display filenames or raw IDs as archive paths.
- Encoder verifies package integrity before export and uses a fixed ZIP timestamp.
- Decoder verifies ZIP checksums, exact entry membership, package structure,
  byte lengths and host-supplied SHA-256 digests.
- Returns `LayoutArchiveImportPreview`, not a filesystem extraction or
  activation command.
- Adds configurable compressed/index/per-asset/expanded byte and count limits.
- Updates tool README/AGENTS ownership boundaries.

## Import trust boundary

The archive adapter does not extract paths to disk. It rejects directories,
duplicate names and unexpected entries. The current archive library decodes an
in-memory archive, so expanded-size checks occur after archive decoding; these
limits are not a complete decompression-bomb defense. Hosts must enforce
compressed upload limits and inspect hostile archives in a worker/isolate or
server-side quarantine boundary, not on a latency-sensitive UI isolate.

Before activation, hosts still need MIME sniffing, malware scanning,
authorization, tenant scoping, durable staging, conflict handling, atomic
activation and cleanup.

## Tests

Tests cover ZIP round-trip, stable asset entry mapping, compressed input limit,
unexpected entries, digest mismatch, export size limits and invalid limits.
Tests are authored but not executed in a Dart-enabled checkout.

## Deliberate omissions

No file picker, filesystem extraction, streaming archive reader/writer,
network/storage provider, crypto implementation, malware scanner, tenant
authorization, database activation, legacy migration, 3D scene data or webcam
monitoring.

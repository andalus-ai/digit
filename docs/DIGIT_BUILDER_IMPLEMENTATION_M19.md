# Layout Builder M19 — Asset Manifest Foundation

## Goal

Define stable, portable asset references for layout documents without coupling shared core to a storage provider, URL scheme, filesystem or binary format.

## Delivered

- Add immutable `LayoutAssetReference` metadata: stable ID, open asset kind, MIME type, display filename, byte length, optional SHA-256 and optional pixel dimensions.
- Add immutable, ordered `LayoutAssetManifest` bound to a layout ID.
- Add strict JSON encode/decode using schema `alhambra.layout.assets`, version 1.
- Reject duplicate IDs, unsafe filenames, invalid MIME/hash metadata, invalid byte lengths and incomplete/non-positive dimensions.
- Keep binary payloads and storage resolution outside layout core.

## Contract

Asset IDs are stable references, not URLs or file paths. A node or extension may refer to an asset ID through an extension-defined property, but the host must validate that the referenced ID exists in the associated manifest. Core does not impose a universal background/image node kind.

The manifest preserves asset order but does not imply rendering order; document node order remains the z-order source. A layout may use the same asset from multiple nodes.

## Host responsibilities

- Upload/download bytes, storage-provider selection and signed URL issuance.
- Tenant and user authorization; ownership and access checks.
- MIME sniffing against actual bytes, malware scanning and file-size/dimension limits.
- SHA-256 calculation/verification, deduplication and immutable asset versioning.
- Garbage collection only after checking references across active layouts, revisions and exports.
- Offline cache, retry/resume, lifecycle, retention and export packaging.

Never trust client-supplied MIME type, filename, dimensions or hash without validating the actual uploaded bytes. Never persist credentials, signed URLs or absolute filesystem paths in the manifest.

## Export/import boundary

A portable export package should contain the canonical layout document, asset manifest and binary assets keyed by stable asset ID. This milestone defines only the metadata contract. ZIP/container format, streaming, integrity verification, import staging, conflict handling and atomic activation are later milestones.

## Deliberate omissions

- No binary upload/storage implementation or network access in pure-Dart core.
- No arbitrary URL, local path or storage-provider key in canonical metadata.
- No automatic insertion of asset references into generic node properties.
- No image/background UI, SVG rendering, custom shape editor, 3D model viewer or webcam/AI monitoring.
- No silent migration of legacy POS/Dashboard/Restaurant data.

## Validation

Pure-Dart tests are authored for round-trip, ordering, duplicate IDs, malformed metadata and schema version rejection. Run formatter, analyzer and tests in the owning Dart checkout before adoption.

# Layout Builder M23 — Asset library and lifecycle

## Reuse before extension

M23 reuses existing core contracts:
- LayoutAssetMetadata and LayoutAssetMetadataCodec for immutable version metadata, ownership scope, licensing, provenance and variants.
- LayoutAssetVersionRef and LayoutAssetPreviewSpec/Presets for stable version pins and rendition intent.
- LayoutAssetImportPolicy for bounded image/vector ingestion assessment.
- LayoutAssetManifest and LayoutPortablePackage for layout-level references and transfer.

Do not add a second metadata schema or byte-storage abstraction to digit_core.

## Package boundary

Add optional pure-Dart package modules/tools/digit_asset_library
(alhambra_digit_asset_library). It depends on digit_core and owns catalog
snapshot, hierarchical collections, immutable version sequencing, explicit
reference-index and conservative garbage-collection planning contracts.

## Invariants

- Asset ID is stable; content changes create a new monotonically increasing version.
- A version's bytes/digest are immutable. Existing layout references remain pinned to the version they selected.
- Ownership scope and owner ID are retained; hash equality never authorizes cross-tenant deduplication or visibility.
- Collections/folders are organizational metadata. Parent links must form an acyclic forest; collection membership pins a concrete version.
- External usage is supplied by authoritative consumers as explicit reference records. Never infer references from filenames or opaque extension properties.
- Quarantined, archived, pending-deletion and deleted states are distinct. Deleted is terminal.
- Garbage collection is a proposal only. The host rechecks all authoritative references, legal holds, retention, authorization and concurrency inside the deletion transaction.

## Host responsibilities

Hosts own database schema/migrations, search, permissions, tenant isolation,
upload/download, signature inspection, hashing, deduplication, malware
scanning, preview/thumbnail generation, audit, retention execution and physical
storage deletion. They must keep reference-index updates consistent with
consumer document transactions and provide idempotent cleanup.

No Flutter asset browser, upload UI, cloud-storage adapter or production
consumer migration is included in M23.

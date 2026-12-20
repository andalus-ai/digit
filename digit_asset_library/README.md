# Alhambra Layout Asset Library

A provider-neutral catalog contract for reusable images, SVG/vector assets,
shapes, textures, fonts and 3D models. It reuses the existing
LayoutAssetMetadata, version references, provenance, licensing and preview
contracts in alhambra_digit_core.

## Included contracts

- Immutable catalog asset records with monotonically increasing metadata versions.
- Lifecycle status: active, archived, quarantined, pending deletion and deleted.
- Hierarchical collections/folders with cycle detection and version-pinned membership.
- Explicit external reference index for layouts and other consumers.
- Conservative garbage-collection planner that proposes only unreferenced
  versions after a retention period.

## Ownership boundary

This package is metadata and policy only. A host owns persistence, search,
permissions, tenant/workspace scope, upload/download, byte hashing, duplicate
detection, malware scanning, preview generation, audit, retention execution,
transactional reference updates and physical deletion.

A collection membership is not an external usage reference. Hosts must build
the reference index from authoritative consumers, including layouts, templates,
backgrounds and extension-owned records. Never infer usage from filenames or
opaque node properties.

The garbage-collection planner does not delete anything. Hosts must re-read
references and re-check authorization, retention, legal holds and concurrent
writes inside the deletion transaction. A version can be collected only when
it has no authoritative references. The planner deliberately leaves the
parent asset record and tombstone lifecycle to the host.

Asset IDs remain stable across immutable versions. New content creates the
next version; it never mutates bytes behind an existing version reference.
Do not merge records across owner scopes or tenants merely because hashes match.

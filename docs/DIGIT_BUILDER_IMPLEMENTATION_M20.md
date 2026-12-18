# Layout Builder M20 — Portable Export/Import Package

## Goal

Define one portable package boundary that combines a canonical layout document,
its asset manifest, explicit node-to-asset usage metadata and the binary bytes
for every packaged asset.

## Delivered

- Add `LayoutPortablePackage` under pure-Dart `digit_core`.
- Add package envelope `alhambra.layout.package`, version 1.
- Keep a JSON index separate from binary payloads; binary payloads are keyed by
  stable asset ID and never embedded as base64 in the index.
- Require document ID and manifest layout ID to match.
- Require exact equality between manifest asset IDs and binary payload IDs.
- Require each usage to reference an existing document node and manifest asset.
- Reject duplicate node/asset/role usage tuples and packaged assets with no
  declared usage.
- Validate byte lengths and declared SHA-256 digests before import staging.
- Keep the SHA-256 implementation injected by the host; no crypto/platform
  dependency is introduced into pure-Dart core.
- Update package README and tooling AGENTS.md with ownership and safety rules.

## Package index

The index has this conceptual shape:

```json
{
  "schema": "alhambra.layout.package",
  "schemaVersion": 1,
  "document": {
    "schema": "alhambra.layout.document",
    "schemaVersion": 1,
    "document": { "id": "floor-main", "nodes": [] }
  },
  "assetManifest": {
    "schema": "alhambra.layout.assets",
    "schemaVersion": 1,
    "layoutId": "floor-main",
    "assets": []
  },
  "assetUsages": [
    { "assetId": "asset-background", "nodeId": "background-node", "role": "background" }
  ]
}
```

Binary entries are supplied separately as `Map<assetId, bytes>`. A host may
serialize the index and binary entries into ZIP or another container without
changing the core contract.

## Asset usage boundary

The core cannot safely infer asset references from arbitrary extension-owned
node properties. The host/extension must provide the explicit usage index and
validate its own property conventions. This supports backgrounds, images,
custom shapes, fonts and future 3D model assets without imposing a universal
asset-bearing node type.

Every binary asset in the package must be referenced by at least one usage.
A single asset may be reused by multiple nodes/roles. Importers may separately
decide whether a referenced asset is allowed by their extension policy.

## Import staging and trust

Constructing a package validates structural references. Before any durable
activation, the host must also call `validateIntegrity` with its SHA-256
implementation, verify actual MIME type and dimensions, enforce size limits,
scan untrusted files, authorize the importing user/tenant and stage assets in
quarantine or temporary storage.

The package model performs no database writes, storage operations, network
requests, tenant checks or activation. Hosts own conflict resolution,
idempotency, transactional activation, audit records and cleanup on failure.

## Deliberate omissions

- No ZIP/archive reader or writer, file picker, drag/drop import or streaming I/O.
- No network/storage provider, signed URL or filesystem path.
- No crypto dependency; digest calculation is injected.
- No malware scanner, MIME sniffer, authorization or tenant policy.
- No automatic discovery of asset IDs in generic node properties.
- No automatic legacy POS/Dashboard/Restaurant migration.
- No 3D scene/camera state or webcam/AI monitoring data.

## Validation

Tests cover index round-trip, separate binary payloads, identity mismatch,
manifest/binary mismatch, invalid usage references, unreferenced assets,
byte-length/hash mismatch, unsupported package versions and defensive copies.
Tests are authored but have not been executed in a Dart-enabled checkout.

# Layout Builder M18 — Canonical Persistence Contract

## Goal

Introduce a versioned, domain-neutral document format for new layout persistence without changing or weakening the lossless M5 legacy codec.

## Delivered

- Add canonical envelope `alhambra.layout.document`, schema version 1.
- Serialize document identity and ordered nodes, including namespaced kind/version, optional domain reference, editor label/group, visibility/locking, geometry and opaque extension properties.
- Decode with explicit schema/version checks, finite geometry validation, nonblank identities, and duplicate node-ID rejection.
- Default absent visibility/locking to visible/unlocked for early v1 payload compatibility.
- Exclude local revision counters, editor selection, viewport, gesture drafts and undo/redo history from durable payloads.
- Keep legacy POS raw/wrapped import/export untouched.

## Schema shape

```json
{
  "schema": "alhambra.layout.document",
  "schemaVersion": 1,
  "document": {
    "id": "layout-id",
    "nodes": [{
      "id": "editor-node-id",
      "kind": "vendor.namespace.component",
      "kindVersion": 1,
      "domainEntityId": "optional-domain-id",
      "name": "Optional editor label",
      "groupId": "optional-flat-editor-group",
      "visible": true,
      "locked": false,
      "geometry": {"left": 0, "top": 0, "width": 100, "height": 60},
      "properties": {}
    }]
  }
}
```

## Compatibility and ownership

- The legacy codec remains a byte-shape-preserving JSON-compatible payload codec; do not route legacy payloads through the canonical mapper without an explicit migration.
- Canonical v1 is a new format, not an automatic rewrite of existing POS layouts.
- Unknown extension kinds remain opaque strings; extension-owned properties remain JSON-compatible and opaque to core.
- Hosts own migration decisions, asset resolution, authorization, tenant scope, durable storage, server concurrency and audit history.
- Domain entity IDs remain references only. The shared editor never creates or deletes domain records.
- A decoded document starts at local revision zero. Never treat that counter as a durable ETag, database version or audit sequence.

## Deliberate omissions

- Asset manifests and background/image references: define in a later asset contract with stable asset IDs, ownership, MIME/type constraints, dimensions, integrity hashes, lifecycle and offline behavior. Do not persist arbitrary URLs.
- External schema registry, JSON Schema publication and cross-language generated clients.
- Automatic legacy migration, because production consumer payloads and serializer compatibility still require characterization evidence.
- 3D scene data, camera/AI overlays and runtime monitoring data.

## Validation

Core codec tests are authored. Formatting, dependency resolution, analysis and tests must run in the owning Dart/Flutter checkout before release. A production rollout also requires real saved-layout exports from each consumer and explicit migration/round-trip tests.

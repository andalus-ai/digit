# Layout Builder M26 — Safe vector/SVG asset processing

## Package boundary

Add optional pure-Dart package `modules/tools/digit_asset_vector`
(`alhambra_digit_asset_vector`). It implements the M24
`LayoutAssetProcessor` contract and depends on `digit_core`,
`digit_asset_processing` and a bounded XML parser. It does not depend on
Flutter, an SVG renderer, storage, network or database.

## Sanitization policy

- Treat SVG as untrusted active content, not as a passive image format.
- Parse XML only after enforcing a source-byte limit. Reject DTD and entity
  declarations before parsing.
- Rebuild from an explicit static SVG element/attribute allow-list.
- Reject scripts, event-handler attributes, style/CSS, foreignObject, hrefs,
  text nodes, unknown elements/attributes and external resource references.
- Permit only same-document `url(#id)` references and validate that each
  target ID exists and is unique.
- Require a finite positive viewBox and enforce element-count, nesting-depth,
  output-byte and profile-dimension limits.
- Preserve exact source asset/version and processing profile/version in the
  immutable rendition metadata.
- Stage sanitized bytes and metadata, then publish through one atomic host
  callback. Cancellation before publication produces no rendition.

## Host responsibilities

Hosts authorize exact source-version resolution, scan/quarantine bytes, hash
and store sanitized output, enforce tenant isolation, bounded concurrency and
process-level CPU/memory limits. Run untrusted parsing away from latency-
sensitive UI isolates. The adapter's structural limits do not replace worker
isolation, upload quotas or malware scanning.

## Explicit exclusions

M26 does not rasterize SVG, render previews, process custom shape catalogs,
load external fonts, support arbitrary CSS, process 3D models or migrate
existing consumers. Unsupported SVG features are rejected rather than
silently retained. Rasterization and 3D remain separate optional adapters.

# Alhambra Layout Asset Vector

Optional provider-neutral SVG sanitization adapter implementing the M24
`LayoutAssetProcessor` contract. It depends on `digit_core`,
`digit_asset_processing` and the Dart `xml` parser. No Flutter, renderer,
storage, network or database dependency is included.

## Safe subset

The processor accepts a deliberately constrained static SVG subset:
basic geometry, groups, gradients, clipping paths, masks and patterns. It
rebuilds output from an element/attribute allow-list. Scripts, event handlers,
CSS/style blocks, external URLs, hrefs, foreign objects, text nodes, DTDs and
entity declarations are rejected. Local `url(#id)` references are retained
only when the target ID exists in the same document.

The processor requires a finite positive `viewBox`, enforces source/output
byte, element-count and nesting-depth limits, and emits sanitized
`image/svg+xml` bytes. It does not rasterize the vector or create preview
images; a later renderer/preview adapter may consume the sanitized output.

## Host responsibilities

The host supplies an authorized exact-version source reader, SHA-256
implementation, rendition ID factory and atomic rendition-batch publisher.
The publisher must commit all output metadata/bytes or none. Run parsing in a
bounded worker/isolate, cap concurrency and enforce process-level CPU/memory
limits. This package's structural limits are additional controls, not a
replacement for worker isolation or malware scanning.

This is a strict compatibility subset, not a general-purpose SVG browser.
Unsupported SVG features are rejected rather than passed through.

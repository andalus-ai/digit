# Alhambra Layout Asset Raster

Optional concrete raster adapter for the M24 asset-processing contracts.
It depends on `digit_core`, `digit_asset_processing` and the Dart
`image` codec package; shared core remains codec-independent.

## Behavior

- Recognizes PNG, JPEG, GIF, WebP, BMP and TIFF signatures before decoding.
- Decodes only the first frame for animated formats; animation preservation is
  not provided.
- Generates PNG thumbnails (maximum side 320), previews (maximum side 1280)
  and optimized images (maximum side from the processing profile).
- Preserves aspect ratio and never upscales.
- Enforces source-byte, decoded-pixel, profile-dimension and output-byte limits.
- Checks cooperative cancellation before decode, between renditions and before
  publication.
- Stages all output bytes and metadata, then calls the host publisher once.
  The publisher must atomically publish the complete batch or publish none.

## Host integration

The host provides an authorized exact-version source reader, an atomic
rendition-batch publisher, SHA-256 implementation, stable rendition ID
factory and optional clock. The reader must enforce tenant/workspace access
and resolve the requested immutable source version. The publisher owns
storage and must make batch publication transactional and idempotent.

This adapter recognizes supported signatures but cannot establish
authorization or malware safety. Run decoding in a bounded worker/isolate with
OS/process memory and CPU limits. The decoded-pixel check occurs after decoder
allocation; it is not a substitute for isolation or upstream resource controls.
Hosts must cap concurrent jobs and source bytes, and verify stored bytes and
metadata before exposing renditions.

All outputs are PNG for predictable preview support. The original source
remains immutable. Reprocessing under another profile version creates new
rendition IDs. SVG, custom shapes, textures and 3D models are separate adapters.

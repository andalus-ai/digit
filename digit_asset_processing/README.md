# Alhambra Layout Asset Processing

Provider-neutral contracts for processing reusable layout assets into immutable renditions.

## Scope

The package defines processing profiles, rendition metadata, job lifecycle and a host processor interface. It supports raster thumbnails/optimized images, sanitized SVG/vector outputs, shape previews, textures and 3D preview/LOD derivatives without depending on a particular codec or rendering engine.

## Safety and ownership

No bytes, file paths, URLs, storage keys, credentials, Flutter, database or network clients are included. The host resolves and authorizes the exact source asset version, inspects signatures, scans uploads, runs decoders/sanitizers in bounded workers or isolated processes, stores outputs, computes SHA-256 and persists job state.

The host must enforce bounded concurrency, CPU/memory/time limits, decompression and pixel limits, SVG external-resource/script restrictions, model parser limits, cancellation, idempotency and tenant authorization. Never decode untrusted content on a latency-sensitive UI isolate.

Renditions are immutable derivatives pinned to the exact source asset version and processing profile version. Reprocessing with a changed profile creates new rendition identities; it does not overwrite existing outputs. A content hash is an integrity/deduplication signal, not an authorization grant.

The processor interface is an adapter contract, not an execution engine or scheduler. The host owns durable queueing, leases, retries, backoff, dead-letter handling, job uniqueness by idempotency key, and atomic publication of rendition metadata after bytes are stored and verified.

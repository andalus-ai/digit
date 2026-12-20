# Alhambra Layout Archive

Optional ZIP container adapter for portable layout packages.

## Dependency direction

- Depends on pure-Dart `alhambra_digit_core` and `archive`.
- Does not add ZIP dependencies or filesystem APIs to `digit_core`.
- Uses M20 `LayoutPortablePackage` as the package contract.
- Hosts own file pickers, file handles, storage, authorization, tenant policy,
  quarantine, malware scanning and transactional activation.

## ZIP layout

The archive contains:

- `layout/package.json`: M20 package index (canonical document, asset
  manifest and explicit asset usage index).
- `layout/assets/<base64url-utf8-asset-id>.bin`: one binary entry per
  manifest asset.

Asset IDs are encoded as a single base64url path segment. Original filenames
are display metadata only and are never used as archive paths. No directories,
symlinks, absolute paths or arbitrary extra entries are accepted.

The encoder fixes the ZIP timestamp for repeatable output. It verifies the
package's declared byte lengths and SHA-256 digests before writing. The decoder
verifies ZIP checksums, package structure, exact entry membership, byte lengths
and SHA-256 digests before returning an import preview.

## Resource limits

`LayoutArchiveLimits` bounds compressed archive bytes, index bytes, per-asset
bytes, total expanded bytes, asset count and entry count. Limits are checked
before returning a preview; the compressed input limit is checked before ZIP
decoding.

The current archive library decodes an in-memory ZIP into an in-memory archive.
Expanded-size checks are applied to decoded entries; they are not a substitute
for a streaming/quarantined import worker against hostile files. Do not decode
untrusted archives on a latency-sensitive UI isolate. Hosts should apply their
own upload limits and run hostile-file inspection in a worker/isolate or
server-side quarantine boundary. A later streaming adapter can strengthen
pre-allocation limits without changing the package contract.

## API

- `LayoutZipArchiveCodec.encode(package, sha256: ...)` creates ZIP bytes.
- `LayoutZipArchiveCodec.decode(bytes, sha256: ...)` returns a
  `LayoutArchiveImportPreview` only after validation.
- `LayoutArchiveImportPreview` is a staging/preview value, not an activation
  command or filesystem extraction result.

The host supplies SHA-256. This package does not select a crypto implementation
or trust the archive's own CRC as a substitute for package-level SHA-256.

## Non-goals

No filesystem extraction, file picker, network/storage provider, tenant
authorization, malware scanner, MIME sniffer, 3D scene state, webcam/AI
monitoring, automatic legacy migration or database activation.


## Expanded-size accounting

The import preview reports the sum of the decoded package-index bytes and
each asset entry's expanded byte length exactly once. Entry size is checked
against the materialized content length before it is included in that total.
The limit is inclusive: a package whose total equals
`maxTotalExpandedBytes` is accepted.

This accounting check runs after the ZIP library has decoded the archive into
memory. It does not prevent allocations made by that decoder; use a quarantined
worker/server boundary for untrusted archives until a streaming/preflight
decoder is introduced.


## ZIP central-directory preflight (M15b)

Before invoking the archive decoder, the adapter parses ZIP32 end-of-central-
directory and central-directory records. It rejects ZIP64 and multi-disk
archives, encrypted or unsupported compression entries, duplicate names,
invalid local-header references, overlapping compressed-data ranges, oversized
declared expanded entries/totals, excessive entry counts and configured
compression-ratio violations.

This is metadata preflight, not a streaming decoder. The ZIP library still
materializes accepted entries in memory. ZIP64 support requires equivalent
checked 64-bit arithmetic and dedicated fixtures before it is enabled.

## Seekable archive InputStream adapter (M15f)

`LayoutArchiveInputStream` adapts a caller-owned
`LayoutArchiveRandomAccessSource` to the pinned `archive` package's
seekable `InputStream` contract. The adapter uses exact range reads and
independent cursor views for subsets; it does not copy the complete compressed
archive. Its `close` methods do not close the caller-owned source.

Always call `LayoutZipArchiveCodec.preflightSource` on the same immutable
source before passing a `LayoutArchiveInputStream` over it to
`ZipDecoder.decodeStream`. The adapter is only the compressed-input boundary:
it does not by itself make decompression, asset staging or total memory usage
bounded. In particular, do not call `toUint8List` on the full archive view.

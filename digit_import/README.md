# Alhambra Layout Import

Host-adaptable staging lifecycle for M20 portable packages and M21 ZIP
previews. This package depends on the pure-Dart layout core and archive
adapter; it adds no persistence or platform APIs.

## Lifecycle

1. Decode and inspect the archive with LayoutZipArchiveCodec.
2. Create a LayoutImportSession with a stable, host-generated session ID.
3. Call stage(); the host quarantines binaries and discovers asset conflicts.
4. Resolve every conflict with resolve().
5. Call validate(); the host verifies authorization, tenant scope, asset
   integrity, extension-owned references and domain constraints.
6. Call commit(); the host atomically activates the layout and its assets.
7. Or call cancel(); the host rolls back staged resources.

The session enforces legal transitions and prevents validation/activation
before all conflicts have explicit resolutions. A failed activation leaves
the stage available for a deliberate retry or cancellation.

## Conflict policies

- keepExisting: reuse a compatible existing asset. The host must verify
  content identity and ensure references resolve to the reused asset.
- replaceExisting: replace content and update all references within the
  same activation transaction.
- keepBoth: allocate a distinct stable ID and rewrite all extension-owned
  references. Shared core treats node properties as opaque; the host/extension
  adapter must rewrite them and validate the rewritten document before
  activation.

The host may reject any policy unsafe for a particular asset kind. Resolution
is never inferred from filenames alone. Hash/metadata matches can inform
suggestions, but authorization and semantic compatibility remain host decisions.

## Host adapter requirements

LayoutImportHost owns quarantine/staging storage, MIME sniffing, malware
scanning, authenticated user and tenant/workspace authorization, conflict
discovery, hash-based deduplication, extension-aware reference rewriting,
domain validation, transactional activation, idempotency keyed by session ID,
rollback, cleanup, audit events and optimistic concurrency checks.

Stage tokens and activation receipts are opaque host values. Do not put
credentials, signed URLs, absolute paths, tenant IDs or storage keys in them.

## Guarantees and limits

The session is a lifecycle coordinator, not a transaction manager. activate()
must be atomic and idempotent in the host implementation; a partial commit is
not repaired here. Hosts must define how an uncertain activation result is
reconciled before retrying. Cancellation cannot undo committed activation.
No database, filesystem, network, UI, webcam or AI dependency is introduced.

# Layout Builder M22 — Import staging and asset lifecycle

## Goal

Add an explicit host-controlled import lifecycle after M20 portable packages
and M21 ZIP decoding. Parsing a ZIP is not permission to persist or activate
its contents.

## Package boundary

Add optional pure-Dart package modules/tools/digit_import
(alhambra_digit_import), depending on digit_archive. It owns the import
session state machine and adapter contracts only. It must not introduce
filesystem, database, network, Flutter, Riverpod, tenant or storage-provider
dependencies.

## Lifecycle and invariants

- Inspect: M21 returns a validated in-memory preview.
- Stage: host copies payloads into temporary/quarantine storage and returns an
  opaque stage token plus conflicts.
- Resolve: every conflict receives an explicit policy: keep existing, replace
  existing, or keep both with a distinct stable asset ID.
- Validate: host checks bytes, hashes, MIME, permissions, tenant scope,
  extension references and domain constraints.
- Commit: host atomically activates document and assets in one transaction.
- Cancel: host rolls back staged resources. Cancellation is not rollback of an
  already committed activation.

The session rejects illegal transitions and blocks validation until all
reported conflicts are resolved. Validation errors prevent commit; warnings
remain visible to the host. Activation failure leaves the stage available for
an explicit retry or cancellation.

## Conflict safety

Hash/metadata matches can suggest deduplication but are not authorization or
semantic equivalence. Keep-existing and replace-existing behavior is host
owned. Keep-both requires a new stable ID and extension-aware rewriting of
opaque node properties and usage indexes. Shared core must never guess where
a particular extension stores asset references.

## Host responsibilities

Host adapters own authentication, tenant/workspace scope, quarantine,
malware scanning, MIME sniffing, storage quotas, deduplication, conflict
policy enforcement, extension-aware reference rewriting, validation,
transactional activation, idempotency, optimistic concurrency, audit and
cleanup. Stage and activation operations must be idempotent for a stable
session ID. Uncertain activation outcomes must be reconciled before retry.

No production consumer is migrated in M22. No editor UI or automatic
legacy-layout migration is included.

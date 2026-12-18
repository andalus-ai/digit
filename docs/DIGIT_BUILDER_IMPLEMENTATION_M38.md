# Layout Builder M38 — Published composite catalog identity and dependency gate

## Audit finding

The shape catalog already resolves composite children by exact asset ID and
version, rejects missing dependencies and cycles, and enforces a dependency
depth budget. However, its published-composite identity check rejected only
null part IDs. Blank and duplicate IDs could pass this boundary even though
the codec and editor contract require unique, nonblank IDs.

## Change

- Centralize the published catalog's part-ID check in one local validation
  helper used by the existing catalog validation path.
- Reject missing, whitespace-only and duplicate IDs within each composite.
- Keep exact version-pinned dependency resolution, cycle detection and depth
  limits in the same immutable snapshot validation.
- Add regression tests for blank and duplicate IDs and document the gate.

## Ownership and publication semantics

The shape package validates a complete candidate catalog snapshot; it does not
persist or authorize publication. Hosts remain responsible for assembling
all required versions under the correct tenant/workspace scope and committing
catalog changes transactionally with their existing asset-library storage.
No second dependency registry, version store or publication service is added.

## Verification

Regression tests are authored. Run the pinned Dart formatter, analyzer and
`digit_asset_shape` package test suite in CI before treating this milestone
as runtime-verified.

# Digit Editor Flutter Compatibility Adapter

> **Deprecated for new integrations.** Use `alhambra_digit_editor` from
> `digit_editor/` for all new Digit editor work.

This package preserves the earlier lightweight Flutter canvas API for existing
consumers while they migrate. It is intentionally not the canonical editor
implementation.

## Why this package remains

The canonical `alhambra_digit_editor` package contains the more complete
editor surface, including touch-oriented selection and transforms, rotation,
image presentation/editing support, resolved image snapshots, and extension
gesture hooks.

The compatibility package retains the earlier widget/registry API. It is kept
separate because its `LayoutEditorCanvas` constructor and renderer registry
are not source-compatible with the canonical canvas. Re-exporting the new
canvas under the old package name would create a misleading compatibility
promise and could break existing consumers.

## Migration policy

1. Keep this package buildable while known consumers still depend on its API.
2. New features belong in `alhambra_digit_editor`, not here.
3. Do not add new domain-specific behavior to this adapter.
4. Migrate consumers explicitly, with tests for renderer registration,
   selection, movement, snapping, and document-change callbacks.
5. Remove this package only after repository-wide and downstream consumer
   searches show no remaining dependency and a deprecation window has elapsed.

The package depends only on Digit's shared core/editor-core contracts and
Flutter. It does not own persistence, authorization, collaboration transport,
or domain workflows.

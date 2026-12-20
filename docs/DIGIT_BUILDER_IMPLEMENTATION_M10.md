# Layout Builder Implementation M10 — Extension Renderer Boundary

## Outcome

M10 consolidates the renderer extension seam in the shared Flutter editor. The
canvas remains domain-neutral; vertical packages contribute renderers without
adding vertical-specific branches to the shared canvas.

## Existing implementation

- `LayoutComponentRenderer` binds one open, namespaced component kind to a
  synchronous painter callback.
- `LayoutComponentRegistry` is immutable, editor-instance scoped, and rejects
  blank or duplicate kinds.
- `LayoutEditorCanvas` accepts an optional registry and dispatches by the
  node's exact kind.
- Unknown kinds retain the generic fallback rendering, so an editor can still
  display documents when an optional extension is absent.
- Renderers receive the original opaque `LayoutNode`, world-space bounds,
  selection state and viewport scale.
- Renderer callbacks are paint-only. They must not mutate documents, perform
  I/O, retain the canvas, or own persistence.

## Extension responsibilities

- POS owns catalog component appearance and POS property editing.
- Dashboard owns widget renderers, chart configuration and Tenun integration.
- Restaurant owns furniture, table, fixture and spatial-asset renderers.
- Inspectors, palettes, tools, domain validation and persistence remain in
  their owning extension or host. They are not part of the generic registry.

## Validation coverage

The Flutter widget tests cover duplicate-kind rejection and dispatch to a
registered renderer. These tests are authored but have not been executed in
this environment. Flutter formatting, analysis and widget-test status must be
verified in CI or a Flutter-enabled checkout.

## Next increment

Resize handles, minimum-size constraints and atomic resize commits are the
next editor interaction milestone. Multi-selection gestures, alignment guides,
layers, keyboard editing and per-node accessibility remain separate work.

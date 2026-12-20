# Digit Studio

Digit Studio is the Flutter workbench and operation viewer for the Digit spatial platform. It provides a domain-preset-driven authoring surface for environments such as restaurants, warehouses, parking facilities, offices and port terminals.

## Current capabilities

- Workbench mode for placing, moving, resizing, rotating, grouping and inspecting spatial elements.
- Domain presets and generators for supported environment types.
- JSON import/export and schema validation.
- Local undo/redo and repository abstraction.
- Operation-view mode with status overlays and utilization summaries.
- In-memory repository by default, with an optional HTTP repository adapter.

## Package boundaries

Studio is an application/presentation package, not the spatial source of truth. Its current `LayoutSchema` and `LayoutElement` model are a legacy Studio document contract. They are not interchangeable with `alhambra_digit_core`'s `LayoutDocument` and `LayoutNode`.

The D2c adapter is introduced in `studio/application/digit_studio_document_adapter.dart`. `DigitStudioDocumentAdapter` maps stable element IDs, type IDs, labels, geometry, rotation, lock/visibility state and opaque extension properties to Core nodes. It carries Studio-owned canvas/domain metadata, parent relationships, operational status and unknown JSON fields in a sidecar keyed by stable IDs, so Core does not absorb application or runtime concepts. Studio coordinates remain metres and map 1:1 to Core logical units; the adapter does not infer or convert units. The sidecar is required to round-trip the legacy Studio JSON contract and must travel with the Core snapshot. It is not a durable canonical Core encoding.

D2d is migrating Studio interaction to `alhambra_digit_editor`. PR #16 introduced the document bridge, including `openJson` for lossless raw persisted JSON input. The Studio-owned `DigitStudioRendererRegistry` adapts a `DomainPreset` into the shared editor's `LayoutComponentRegistry`; it paints design-time asset shapes and labels while leaving live status overlays to the host/runtime projection. Do not import Studio domain catalogs or operational status into `digit_editor`. `DigitStudioEditorSession` is the host-facing paired Core-document/Studio-sidecar boundary: it owns one Core undo history, rejects stale revisions, and carries sidecar data through commit/undo/redo. It does not yet replace `StudioController` or wire the shared canvas into the production screen. The shared `LayoutEditorCanvas` exposes `DigitEditorHistoryMode.selfManaged` for standalone use and `DigitEditorHistoryMode.hostControlled` for a host-owned session. Host-controlled mode removes the canvas's private undo/redo path and emits completed document updates only; the host routes undo/redo through `DigitStudioEditorSession`. The controlled-history adapter is implemented independently of Studio screen wiring. Do not replace the legacy Studio canvas until responsive composition and interaction parity tests are complete.

Future domain packs should register catalogs, generators, inspectors, renderers and runtime projections instead of adding domain-specific branches throughout the shared editor.

## Shared editor integration

Use `DigitStudioSharedEditor` when embedding the canonical shared canvas in a Studio host. Supply a retained `DigitStudioEditorSession`, the selected `DomainPreset`, controlled selected-node IDs and selection callback, and an `onSessionChanged` callback. The adapter creates the domain renderer registry, selects host-managed history, and forwards completed edits/undo/redo through the paired session. The host remains responsible for rebuilding/persisting after the callback, saving `session.toStudioJson()`, and rendering operational overlays separately. Do not create another geometry history stack in the embedding screen.

## Persistence

`LayoutRepository` is the persistence boundary. The in-memory implementation is the default. `RestLayoutRepository` is optional and expects an HTTP backend that stores the Studio schema as JSON. It is a development adapter, not a complete multi-tenant production persistence contract: authentication, tenant/workspace authorization, optimistic concurrency, audit and durable publication must be enforced by the host/backend.

## Getting started

Add `digit_studio` to a Flutter application and wrap the Studio screen in a `ProviderScope`:

```dart
import 'package:digit_studio/digit_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runApp(
    const ProviderScope(
      child: MaterialApp(home: StudioScreen()),
    ),
  );
}
```

Override `layoutBackendConfigProvider` at application startup to use a configured backend. Otherwise the Studio runs with an in-memory repository.

## Validation

Run `flutter pub get`, `flutter analyze` and `flutter test` from this package directory. The repository integration CI is not yet established, so package-local checks must be recorded separately from cross-package integration results.


### Host-controlled shared canvas

For a new opt-in Studio route, prefer `DigitStudioHostEditor` with a retained `DigitStudioHostController`:

```dart
final host = DigitStudioHostController.openJson(persistedStudioJson);

DigitStudioHostEditor(
  host: host,
  preset: DomainPresets.restaurant,
);
```

The widget listens to host notifications and routes selection, completed canvas edits, undo and redo through the same controller. The host's snap preference is applied independently from whether the grid is painted. Persist `host.snapshot.toStudioJson()` so the Studio sidecar and unknown fields are retained. Dispose the host with the owning route/state. The older `DigitStudioSharedEditor` remains available for lower-level integrations that deliberately manage session notifications and selection themselves. This is an opt-in composition; the production `StudioScreen` is not switched by this change.

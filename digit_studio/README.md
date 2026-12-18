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

The D2c adapter is introduced in `studio/application/digit_studio_document_adapter.dart`. `DigitStudioDocumentAdapter` maps stable element IDs, type IDs, labels, geometry, rotation, lock/visibility state and opaque extension properties to Core nodes. It carries Studio-owned canvas/domain metadata, parent relationships, operational status and unknown JSON fields in a sidecar keyed by stable IDs, so Core does not absorb application or runtime concepts. Studio coordinates remain metres and map 1:1 to Core logical units; the adapter does not infer or convert units. The sidecar is required to round-trip the legacy Studio JSON contract and must travel with the Core snapshot. It is not a durable canonical Core encoding. The next integration milestone moves canvas interaction to the shared `alhambra_digit_editor` package. Do not silently replace the Studio JSON wire format or delete its current canvas before compatibility fixtures and host consumers are migrated.

Domain presets and generators are initial extension examples. Future domain packs should register catalogs, generators, inspectors and runtime projections instead of adding domain-specific branches throughout the shared editor.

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

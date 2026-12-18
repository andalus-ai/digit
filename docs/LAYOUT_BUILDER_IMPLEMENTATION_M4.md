# Shared layout implementation M4

**Status:** first pure-Dart geometry extraction and legacy-format characterization fixture.
**Base:** M3 architecture decision.
**Scope:** shared geometry only; no editor extraction or domain migration.

## Implemented

- Added `modules/tools/digit_core` as the initial `alhambra_digit_core` pure-Dart package.
- Added immutable `LayoutPoint`, `LayoutSize` and `LayoutRect` primitives.
- Added explicit validation for non-finite coordinates and negative dimensions.
- Added unit tests for translation, position/size conversion, rectangle containment and invalid geometry.
- Added a representative legacy POS raw-layout fixture at `modules/tools/digit_core/test/fixtures/legacy_pos_digit_v1.json`.

## Legacy serialization facts captured

The existing `ComponentData.toJson()` writes component geometry as scalar `x`, `y`, `width` and `height` fields. It also writes `id`, `type`, `style`, `properties`, `responsiveProperties`, `constraints`, `isLocked` and `isVisible`.

The legacy `LayoutState.toJson()` writes `id`, `name`, `components`, `gridSettings`, `config`, `selectedComponentId`, `selectedComponentIds`, `gridColumns` and `gridRows`. The export wrapper uses schema `kaysir.layout.export` and schema version 1, with the raw layout nested under `layout`.

The fixture records one representative raw layout using the current field names and defaults. It is a characterization artifact, not a replacement codec or proof of compatibility across all historical saved layouts.

## Boundaries retained

- No legacy serializer, package API, import path or persisted format was changed.
- No Flutter presentation fields were moved into the core.
- POS component kinds remain POS-owned; the core does not define a universal component enum.
- No Restaurant, Dashboard or live operational state was introduced.
- Neither duplicated legacy source tree was moved or deleted.

## Validation status

The geometry tests are authored but have not been executed in this environment. Dart/Flutter formatting, analysis, package resolution, fixture round-trip through the legacy Flutter serializer, and full consumer/persistence characterization remain required in the owning checkout/CI. The package manifest follows the SDK floor observed in the existing `ky_digit_builder` package; workspace-level constraints still need validation.

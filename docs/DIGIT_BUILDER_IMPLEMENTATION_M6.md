# Shared layout implementation M6

**Status:** semantic read-only compatibility view added; runtime verification pending.
**Base:** merged M5 legacy JSON codec.
**Scope:** common layout/component metadata and geometry projection; no consumer migration.

## Implemented

- Adds `LegacyLayoutView` and `LegacyComponentView` as read-only projections over
  the M5 `LegacyLayoutDocument`.
- Exposes layout ID/name, component ID/type key, lock/visibility flags and
  geometry when all four legacy geometry fields are valid.
- Uses `LayoutRect` for valid geometry; missing, malformed or negative
  dimensions produce diagnostics and a null geometry view rather than guessed
  defaults.
- Keeps unknown component type values available through `rawKindValue` and
  extension-owned fields through defensive `rawData` copies.
- Retains the original document as the only re-encoding source of truth.
- Reports malformed component entries without modifying or removing them from
  the original payload.

## Compatibility and fixture status

The existing `legacy_pos_digit_v1.json` fixture remains a characterization
fixture based on the known serialization shape. It is not represented as a
production export captured from an installation. No real saved-layout export
was available for this milestone.

The view intentionally does not:
- map legacy component kinds to a closed enum;
- apply defaults for missing geometry or metadata;
- rewrite the document, normalize fields or migrate schema versions;
- interpret presentation styles or extension-owned properties;
- validate Restaurant capacity, clearance, walls, doors or access routes;
- migrate POS, Dashboard or Restaurant consumers.

A production migration gate still requires representative real exports from
each owning consumer, comparison against the actual legacy serializer, and
consumer-level characterization tests.

## Validation

Tests cover valid geometry projection, missing geometry, malformed numeric and
type values, malformed component entries, defensive copies and preservation
through the original codec. Tests are authored but have not been run in this
environment. Dart format, package resolution, analysis and unit tests remain
required in the owning checkout.

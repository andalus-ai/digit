# Shared layout implementation M5

**Status:** lossless legacy JSON compatibility boundary added; runtime verification pending.
**Base:** merged M4 geometry package.
**Scope:** raw legacy layout and export-package preservation; no domain model migration.

## Implemented

- Added `LegacyLayoutDocument` and `LegacyLayoutCodec` to the pure-Dart
  `alhambra_digit_core` package.
- Supports raw legacy layout objects and the known
  `kaysir.layout.export` wrapper at schema version 1.
- Preserves the original root and layout structures, unknown component type
  keys, extension-owned nested values, export summary/metadata and unknown
  root fields.
- Uses defensive copies so callers cannot mutate the stored snapshot through
  returned maps.
- Rejects malformed known export wrappers and unsupported versions of the
  known wrapper explicitly.
- Adds tests for raw-layout round trips, unknown component kinds, opaque nested
  fields, export metadata, defensive copies and unsupported wrapper versions.

## Important distinction

This codec preserves JSON structure. It does not decode component JSON into
legacy `ComponentData` objects, apply legacy defaults, convert Flutter style
types, or prove semantic equivalence with the old editor. It does not yet write
a new versioned canonical document envelope.

Unknown schemas are treated as opaque raw JSON, not as recognized export
packages. The known legacy export wrapper is only accepted at version 1.

## Boundaries retained

- Existing legacy serializers and package APIs are unchanged.
- No existing POS/Dashboard/Restaurant consumer is migrated.
- No source tree is moved or deleted.
- No new universal component enum or domain renderer is introduced.
- No editor-session, collaboration, tenant or operational state is added to
  the persisted shared document model.

## Validation status

Tests are authored but have not been run in this environment. CI must run
Dart formatting, package resolution, analysis and tests. Before any consumer
migration, add saved-layout fixtures from real installations and compare
legacy Flutter serializer output against codec round trips. A semantic adapter
must be separately specified and must not coerce unknown component kinds.

## Next

M6 should add real-world golden fixtures and a semantic compatibility adapter
that exposes geometry and common envelope metadata while retaining the raw
payload as the source of truth. It should test missing-field defaults and
legacy enum fallback behavior explicitly, without losing original unknown
values on re-encode.

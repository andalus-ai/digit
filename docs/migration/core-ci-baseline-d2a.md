# Core CI baseline findings — D2a

## Observed run

- Workflow: `Digit Core` (`.github/workflows/digit-core.yml`).
- Main-branch run: [#2](https://github.com/andalus-ai/digit/actions/runs/50338458217).
- Commit: `ce643dbed0434e2fff3f58bdd99c6c5a2a3656a4` (merge of PR #10).
- Dependency resolution passed.
- `dart format --output=none --set-exit-if-changed .` failed with exit code 65.
- Analyze and test steps were skipped by the workflow after the format failure.

## Failure classes observed in the formatter log

The log reports parser errors where the declared class is named `Digit*` but its constructor remains named `Layout*`. Examples include:

- `digit_asset_import_policy.dart`: `DigitAssetImportLimits`, `DigitAssetImportInspection`, `DigitAssetImportAssessment`, `DigitAssetPreviewSpec`, and `DigitAssetImportPolicy` constructor.
- `digit_asset_metadata.dart`: `DigitAssetReference`, `DigitAssetProvenance`, `DigitAssetLicense`, `DigitAssetVariant`, and `DigitAssetMetadata`.
- `digit_image_presentation.dart`: image calibration, physical dimensions, asset version reference, normalized crop, and canvas background declarations.
- `digit_transform.dart`: `DigitTransform` constructor.
- `geometry/digit_point.dart` and `geometry/digit_size.dart`: point and size constructors.
- `digit_document.dart`: private document constructor remains `LayoutDocument._` inside `DigitDocument`.

The formatter also reports ordinary formatting changes across additional Core source and test files. The complete failing output is retained in the GitHub Actions job log.

## Required repair sequence

1. Audit every Core declaration and constructor pair, including factories, named constructors, static references, return types, and public barrels.
2. Keep one canonical declared `Digit*` type per new API and provide explicit `Layout*` typedef aliases only where compatibility is required. Constructor names must match the declared class.
3. Check all existing imports and tests after the type/alias corrections; do not do blind global replacements that rename persisted JSON keys or domain schema identifiers.
4. Run `dart format` and commit formatter output.
5. Run `dart analyze --fatal-warnings` and `dart test --reporter expanded` in CI; record each result separately.
6. Resume D2c only after the Core package parses and its quality gates pass.

## D2c mapping facts captured for the follow-up

- Studio `Point2D` and `Size2D` explicitly use **metres**.
- Studio document metadata includes `id`, `name`, `domainType`, `canvasSize`, `gridSize`, and `updatedAt`.
- Studio elements include `id`, `typeId`, `label`, position, size, rotation, optional `parentId`, `status`, `locked`, and namespaced `properties`.
- Core geometry currently describes its values as logical layout units and does not declare a physical unit. The adapter must therefore use an explicit unit policy/configuration; it must not silently treat Studio metres as Core units.
- Core `DigitNode` currently models kind/version, domain entity ID, name, flat group ID, visibility/lock, geometry, transform, and opaque properties. It has no direct parent relationship or Studio operational status field.
- Studio `fromJson`/`toJson` currently handles known keys only; unknown-field preservation needs a compatibility envelope or explicit extension data before round-trip migration.

These are observed source facts, not a claim that the adapter has been implemented.

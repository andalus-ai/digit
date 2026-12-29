/// Platform-neutral primitives shared by Alhambra layout extensions.
///
/// This package intentionally has no Flutter, Riverpod, or domain dependencies.
library;

export 'src/geometry/digit_point.dart';
export 'src/geometry/digit_rect.dart';
export 'src/geometry/digit_size.dart';
export 'src/assets/digit_asset_manifest.dart';
export 'src/assets/digit_asset_reference.dart';
export 'src/assets/digit_portable_package.dart';
export 'src/digit_document.dart';
export 'src/serialization/canonical_digit_codec.dart';
export 'src/serialization/legacy_digit_document.dart';
export 'src/serialization/legacy_digit_view.dart';

export 'src/digit_asset_metadata.dart';
export 'src/digit_asset_metadata_codec.dart';
export 'src/digit_asset_import_policy.dart';

export 'src/digit_shape_definition.dart';
export 'src/digit_image_presentation.dart';
export 'src/digit_transform.dart';
export 'src/digit_view_projection.dart';
export 'src/digit_level_view.dart';
export 'src/digit_spatial_geometry.dart';
export 'src/digit_spatial_document.dart';
export 'src/serialization/digit_spatial_document_codec.dart';

export 'src/digit_spatial_geometry.dart';

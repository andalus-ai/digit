/// A version-pinned glTF asset placed in a Digit 3D scene.
///
/// [assetPath] is an application asset-bundle path. It is intentionally not a
/// network URL or persisted renderer object. The host resolves a Digit asset
/// reference/version to this adapter input.
final class DigitSceneAsset {
  const DigitSceneAsset({
    required this.id,
    required this.label,
    required this.assetPath,
    required this.centerX,
    required this.centerY,
    required this.elevation,
    this.scaleX = 1,
    this.scaleY = 1,
    this.scaleZ = 1,
    this.fallbackWidth = 1,
    this.fallbackDepth = 1,
    this.fallbackHeight = 1,
    this.fallbackColor = 0xff607d8b,
    this.levelId,
  });

  final String id;
  final String label;
  final String assetPath;
  final double centerX;
  final double centerY;
  final double elevation;
  final double scaleX;
  final double scaleY;
  final double scaleZ;
  final double fallbackWidth;
  final double fallbackDepth;
  final double fallbackHeight;
  final int fallbackColor;

  /// Optional stable level ID; null means the asset is not level-scoped.
  final String? levelId;

  DigitSceneAsset validated() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Scene asset ID cannot be blank.');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(
        label,
        'label',
        'Scene asset label cannot be blank.',
      );
    }
    if (levelId != null && levelId!.trim().isEmpty) {
      throw ArgumentError.value(
        levelId,
        'levelId',
        'Level ID cannot be blank.',
      );
    }
    final hasUriScheme = RegExp(
      r'^[a-zA-Z][a-zA-Z0-9+.-]*:',
    ).hasMatch(assetPath);
    if (assetPath.trim().isEmpty ||
        hasUriScheme ||
        !assetPath.toLowerCase().endsWith('.glb')) {
      throw ArgumentError.value(
        assetPath,
        'assetPath',
        'Use an application asset-bundle .glb path, not a URL.',
      );
    }
    final values = [
      centerX,
      centerY,
      elevation,
      scaleX,
      scaleY,
      scaleZ,
      fallbackWidth,
      fallbackDepth,
      fallbackHeight,
    ];
    if (values.any((value) => !value.isFinite)) {
      throw ArgumentError(
        'Asset transforms and fallback dimensions must be finite.',
      );
    }
    if (scaleX <= 0 ||
        scaleY <= 0 ||
        scaleZ <= 0 ||
        fallbackWidth <= 0 ||
        fallbackDepth <= 0 ||
        fallbackHeight <= 0) {
      throw ArgumentError(
        'Asset scales and fallback dimensions must be positive.',
      );
    }
    if (fallbackColor < 0 || fallbackColor > 0xffffffff) {
      throw ArgumentError.value(
        fallbackColor,
        'fallbackColor',
        'Color must be an unsigned 32-bit ARGB value.',
      );
    }
    return this;
  }
}

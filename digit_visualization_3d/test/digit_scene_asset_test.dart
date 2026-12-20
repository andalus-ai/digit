import 'package:alhambra_digit_visualization_3d/digit_visualization_3d.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DigitSceneAsset', () {
    test(
      'accepts a version-resolved bundle asset with explicit fallback bounds',
      () {
        const asset = DigitSceneAsset(
          id: 'oven-01',
          label: 'Kitchen oven',
          assetPath: 'assets/models/oven.glb',
          centerX: 4,
          centerY: 3,
          elevation: 0,
          scaleX: 1,
          scaleY: 1,
          scaleZ: 1,
          fallbackWidth: 1.2,
          fallbackDepth: 0.9,
          fallbackHeight: 1.8,
        );

        expect(asset.validated(), same(asset));
      },
    );

    test('rejects blank IDs, labels and asset paths', () {
      const asset = DigitSceneAsset(
        id: ' ',
        label: 'Oven',
        assetPath: 'assets/oven.glb',
        centerX: 0,
        centerY: 0,
        elevation: 0,
      );

      expect(asset.validated, throwsArgumentError);
    });

    test('rejects remote URLs and invalid fallback dimensions', () {
      const remote = DigitSceneAsset(
        id: 'oven-01',
        label: 'Oven',
        assetPath: 'https://example.com/oven.glb',
        centerX: 0,
        centerY: 0,
        elevation: 0,
      );
      const invalidFallback = DigitSceneAsset(
        id: 'oven-02',
        label: 'Oven',
        assetPath: 'assets/oven.glb',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        fallbackHeight: 0,
      );
      const wrongExtension = DigitSceneAsset(
        id: 'oven-03',
        label: 'Oven',
        assetPath: 'assets/oven.obj',
        centerX: 0,
        centerY: 0,
        elevation: 0,
      );

      expect(remote.validated, throwsArgumentError);
      expect(wrongExtension.validated, throwsArgumentError);
      expect(invalidFallback.validated, throwsArgumentError);
    });
  });

  group('level membership inputs', () {
    test('rejects blank level IDs on boxes and model assets', () {
      const box = DigitSceneBox(
        id: 'table-01',
        label: 'Table',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        width: 1,
        depth: 1,
        height: 1,
        levelId: ' ',
      );
      const asset = DigitSceneAsset(
        id: 'oven-01',
        label: 'Oven',
        assetPath: 'assets/oven.glb',
        centerX: 0,
        centerY: 0,
        elevation: 0,
        levelId: ' ',
      );

      expect(box.validated, throwsArgumentError);
      expect(asset.validated, throwsArgumentError);
    });
  });

  group('DigitSceneLevel', () {
    test('accepts absolute elevation and explicit floor extents', () {
      const level = DigitSceneLevel(
        id: 'level-02',
        label: 'First floor',
        centerX: 10,
        centerY: 8,
        width: 20,
        depth: 16,
        elevation: 3.2,
        floorThickness: 0.12,
      );

      expect(level.validated(), same(level));
    });

    test(
      'rejects invalid extents, non-finite elevation and blank identity',
      () {
        const invalidWidth = DigitSceneLevel(
          id: 'level-01',
          label: 'Ground',
          centerX: 0,
          centerY: 0,
          width: 0,
          depth: 10,
          elevation: 0,
        );
        const invalidElevation = DigitSceneLevel(
          id: 'level-02',
          label: 'First',
          centerX: 0,
          centerY: 0,
          width: 10,
          depth: 10,
          elevation: double.infinity,
        );
        const blankId = DigitSceneLevel(
          id: ' ',
          label: 'Ground',
          centerX: 0,
          centerY: 0,
          width: 10,
          depth: 10,
          elevation: 0,
        );

        expect(invalidWidth.validated, throwsArgumentError);
        expect(invalidElevation.validated, throwsArgumentError);
        expect(blankId.validated, throwsArgumentError);
      },
    );
  });

  group('DigitSceneNodeIdResolver', () {
    test('resolves a primitive mesh by its stable Digit node ID', () {
      final node = Node(name: 'table-01');

      expect(DigitSceneNodeIdResolver.resolve(node, {'table-01'}), 'table-01');
    });

    test('walks nested GLB mesh ancestors to the owning asset ID', () {
      final assetRoot = Node(name: 'oven-01');
      final gltfNode = Node(name: 'oven-body');
      final meshNode = Node(name: 'mesh-0');
      assetRoot.add(gltfNode);
      gltfNode.add(meshNode);

      expect(
        DigitSceneNodeIdResolver.resolve(meshNode, {'oven-01'}),
        'oven-01',
      );
    });

    test('does not return renderer-only names as Digit IDs', () {
      final root = Node(name: 'asset-root');
      final mesh = Node(name: 'mesh-0');
      root.add(mesh);

      expect(
        DigitSceneNodeIdResolver.resolve(mesh, {'table-01', 'oven-01'}),
        isNull,
      );
    });
  });
}

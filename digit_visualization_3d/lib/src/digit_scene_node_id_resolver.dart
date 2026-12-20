import 'package:flutter_scene/scene.dart';

/// Resolves a renderer hit to the closest owning Digit scene-node ID.
///
/// GLB imports commonly produce nested mesh nodes. The owning [SceneModel]
/// root carries the Digit ID, so resolution walks ancestors instead of
/// assuming the intersected mesh itself has that ID.
abstract final class DigitSceneNodeIdResolver {
  static String? resolve(Node hitNode, Set<String> knownDigitNodeIds) {
    Node? current = hitNode;
    while (current != null) {
      if (knownDigitNodeIds.contains(current.name)) return current.name;
      current = current.parent;
    }
    return null;
  }
}

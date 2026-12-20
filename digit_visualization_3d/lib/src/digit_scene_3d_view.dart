import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'digit_scene_asset.dart';
import 'digit_scene_box.dart';
import 'digit_scene_level.dart';
import 'digit_scene_node_id_resolver.dart';
import 'digit_renderer_ray_adapter.dart';
import 'digit_scene_picker.dart';

/// Interactive, read-only 3D visualization for Digit scene boxes and assets.
///
/// Digit's Z-up world is adapted to the renderer's Y-up convention here.
/// Renderer objects and camera state never enter the Digit document.
class DigitScene3DView extends StatefulWidget {
  const DigitScene3DView({
    super.key,
    required this.boxes,
    this.assets = const [],
    this.levels = const [],
    this.visibleLevelIds,
    this.showLevelFloors = true,
    this.selectedNodeIds = const {},
    this.selectionColor = 0xffffc857,
    this.backgroundColor = const Color(0xff171c24),
    this.onNodeSelected,
    this.initialAzimuth = math.pi / 4,
    this.initialElevation = math.pi / 6,
  });

  final List<DigitSceneBox> boxes;
  final List<DigitSceneAsset> assets;
  /// Explicit level descriptors with absolute world-space elevations.
  final List<DigitSceneLevel> levels;
  /// Null shows every level; an empty set hides every level-scoped object.
  final Set<String>? visibleLevelIds;
  /// Whether visible levels include their visualization-only floor slabs.
  final bool showLevelFloors;
  /// Stable IDs selected by the host editor session; selection is not owned here.
  final Set<String> selectedNodeIds;
  /// ARGB tint used to highlight selected primitive boxes.
  final int selectionColor;
  final Color backgroundColor;
  final ValueChanged<String>? onNodeSelected;
  final double initialAzimuth;
  final double initialElevation;

  @override
  State<DigitScene3DView> createState() => _DigitScene3DViewState();
}

class _DigitScene3DViewState extends State<DigitScene3DView> {
  final Map<String, _CachedMesh> _meshCache = {};
  final Map<int, Offset> _pointerDownPositions = {};
  double _azimuth = math.pi / 4;
  double _elevation = math.pi / 6;
  double _distance = 12;
  Offset? _lastFocalPoint;
  double _lastScale = 1;
  late vm.Vector3 _target;
  Scene? _scene;
  Size _viewportSize = Size.zero;
  bool _multiPointerGesture = false;

  @override
  void initState() {
    super.initState();
    _azimuth = widget.initialAzimuth;
    _elevation = widget.initialElevation;
    _target = _calculateTarget(_cameraBounds);
    _distance = _calculateDistance(_cameraBounds);
  }

  @override
  void didUpdateWidget(covariant DigitScene3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.boxes, widget.boxes) ||
        !identical(oldWidget.assets, widget.assets) ||
        !identical(oldWidget.levels, widget.levels) ||
        !identical(oldWidget.visibleLevelIds, widget.visibleLevelIds) ||
        oldWidget.showLevelFloors != widget.showLevelFloors) {
      _target = _calculateTarget(_cameraBounds);
      _distance = _calculateDistance(_cameraBounds);
    }
  }

  List<DigitSceneBox> get _cameraBounds => [
        ..._visibleBoxes,
        for (final asset in _visibleAssets)
          DigitSceneBox(
            id: asset.id,
            label: asset.label,
            centerX: asset.centerX,
            centerY: asset.centerY,
            elevation: asset.elevation,
            width: asset.fallbackWidth * asset.scaleX,
            depth: asset.fallbackDepth * asset.scaleY,
            height: asset.fallbackHeight * asset.scaleZ,
          ),
        for (final level in _visibleLevels)
          DigitSceneBox(
            id: _levelFloorCacheId(level.id),
            label: level.label,
            centerX: level.centerX,
            centerY: level.centerY,
            elevation: level.elevation - level.floorThickness,
            width: level.width,
            depth: level.depth,
            height: level.floorThickness,
            color: level.floorColor,
          ),
      ];

  bool _isLevelVisible(String? levelId) =>
      levelId == null ||
      widget.visibleLevelIds == null ||
      widget.visibleLevelIds!.contains(levelId);

  List<DigitSceneBox> get _visibleBoxes =>
      widget.boxes.where((box) => _isLevelVisible(box.levelId)).toList(growable: false);

  List<DigitSceneAsset> get _visibleAssets =>
      widget.assets.where((asset) => _isLevelVisible(asset.levelId)).toList(growable: false);

  List<DigitSceneLevel> get _visibleLevels => widget.levels
      .where((level) =>
          widget.visibleLevelIds == null || widget.visibleLevelIds!.contains(level.id))
      .toList(growable: false);

  Set<String> get _liveNodeIds => {
        ..._visibleBoxes.map((box) => box.id),
        ..._visibleAssets.map((asset) => asset.id),
      };

  String _levelFloorCacheId(String levelId) => '__digit_level_floor__:$levelId';

  Set<String> get _liveMeshIds => {
        ..._liveNodeIds,
        if (widget.showLevelFloors)
          ..._visibleLevels.map((level) => _levelFloorCacheId(level.id)),
      };

  void _validateSceneHierarchy() {
    if (widget.selectionColor < 0 || widget.selectionColor > 0xffffffff) {
      throw ArgumentError.value(
        widget.selectionColor,
        'selectionColor',
        'Color must be an unsigned 32-bit ARGB value.',
      );
    }
    final levelIds = <String>{};
    for (final level in widget.levels) {
      level.validated();
      if (!levelIds.add(level.id)) {
        throw ArgumentError.value(level.id, 'levels', 'Level IDs must be unique.');
      }
    }
    if (widget.visibleLevelIds != null &&
        !levelIds.containsAll(widget.visibleLevelIds!)) {
      throw ArgumentError('Visible level IDs must reference declared scene levels.');
    }
    for (final box in widget.boxes) {
      box.validated();
      if (box.levelId != null && !levelIds.contains(box.levelId)) {
        throw ArgumentError.value(box.levelId, 'box.levelId', 'Unknown scene level ID.');
      }
    }
    for (final asset in widget.assets) {
      asset.validated();
      if (asset.levelId != null && !levelIds.contains(asset.levelId)) {
        throw ArgumentError.value(asset.levelId, 'asset.levelId', 'Unknown scene level ID.');
      }
    }
  }

  vm.Vector3 _toRendererPosition(DigitSceneBox box) =>
      vm.Vector3(box.centerX, box.elevation + box.height / 2, -box.centerY);

  double _halfExtentX(DigitSceneBox box) {
    final radians = box.rotationDeg * math.pi / 180;
    return (math.cos(radians).abs() * box.width +
            math.sin(radians).abs() * box.depth) /
        2;
  }

  double _halfExtentY(DigitSceneBox box) {
    final radians = box.rotationDeg * math.pi / 180;
    return (math.sin(radians).abs() * box.width +
            math.cos(radians).abs() * box.depth) /
        2;
  }

  vm.Vector3 _calculateTarget(List<DigitSceneBox> boxes) {
    if (boxes.isEmpty) return vm.Vector3.zero();
    final minX = boxes
        .map((box) => box.centerX - _halfExtentX(box))
        .reduce((a, b) => a < b ? a : b);
    final maxX = boxes
        .map((box) => box.centerX + _halfExtentX(box))
        .reduce((a, b) => a > b ? a : b);
    final minY = boxes
        .map((box) => box.centerY - _halfExtentY(box))
        .reduce((a, b) => a < b ? a : b);
    final maxY = boxes
        .map((box) => box.centerY + _halfExtentY(box))
        .reduce((a, b) => a > b ? a : b);
    final minZ = boxes
        .map((box) => box.elevation)
        .reduce((a, b) => a < b ? a : b);
    final maxZ = boxes
        .map((box) => box.elevation + box.height)
        .reduce((a, b) => a > b ? a : b);
    return vm.Vector3(
      (minX + maxX) / 2,
      (minZ + maxZ) / 2,
      -(minY + maxY) / 2,
    );
  }

  double _calculateDistance(List<DigitSceneBox> boxes) {
    if (boxes.isEmpty) return 12;
    final minX = boxes
        .map((box) => box.centerX - _halfExtentX(box))
        .reduce((a, b) => a < b ? a : b);
    final maxX = boxes
        .map((box) => box.centerX + _halfExtentX(box))
        .reduce((a, b) => a > b ? a : b);
    final minY = boxes
        .map((box) => box.centerY - _halfExtentY(box))
        .reduce((a, b) => a < b ? a : b);
    final maxY = boxes
        .map((box) => box.centerY + _halfExtentY(box))
        .reduce((a, b) => a > b ? a : b);
    final minZ = boxes
        .map((box) => box.elevation)
        .reduce((a, b) => a < b ? a : b);
    final maxZ = boxes
        .map((box) => box.elevation + box.height)
        .reduce((a, b) => a > b ? a : b);
    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final spanZ = maxZ - minZ;
    final diagonal = math.sqrt(
      spanX * spanX + spanY * spanY + spanZ * spanZ,
    );
    return (diagonal * 1.8).clamp(4.0, 100000.0).toDouble();
  }

  _CachedMesh _meshFor(DigitSceneBox box) {
    box.validated();
    final current = _meshCache[box.id];
    if (current != null && current.matches(box)) return current;
    final material = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(
        ((box.color >> 16) & 0xff) / 255,
        ((box.color >> 8) & 0xff) / 255,
        (box.color & 0xff) / 255,
        ((box.color >> 24) & 0xff) / 255,
      )
      ..roughnessFactor = 0.72;
    final next = _CachedMesh(
      width: box.width,
      depth: box.depth,
      height: box.height,
      color: box.color,
      geometry: CuboidGeometry(
        vm.Vector3(box.width, box.height, box.depth),
      ),
      material: material,
    );
    _meshCache[box.id] = next;
    return next;
  }

  List<Widget> _sceneNodes() {
    final liveIds = _liveMeshIds;
    _meshCache.removeWhere((id, _) => !liveIds.contains(id));
    return [
      if (widget.showLevelFloors)
        for (final level in _visibleLevels)
          _levelFloorNode(level),
      for (final box in _visibleBoxes)
        _boxNode(box),
      for (final asset in _visibleAssets)
        _assetNode(asset),
      _SceneScopeCapture(onScene: (scene) => _scene = scene),
    ];
  }

  Widget _levelFloorNode(DigitSceneLevel level) {
    final box = DigitSceneBox(
      id: _levelFloorCacheId(level.id),
      label: level.label,
      centerX: level.centerX,
      centerY: level.centerY,
      elevation: level.elevation - level.floorThickness,
      width: level.width,
      depth: level.depth,
      height: level.floorThickness,
      color: level.floorColor,
    );
    final floor = _meshFor(box);
    return SceneMesh(
      key: ValueKey(_levelFloorCacheId(level.id)),
      name: _levelFloorCacheId(level.id),
      geometry: floor.geometry,
      material: floor.material,
      position: _toRendererPosition(box),
    );
  }

  Widget _boxNode(DigitSceneBox box) {
    final renderBox = widget.selectedNodeIds.contains(box.id)
        ? DigitSceneBox(
            id: box.id,
            label: box.label,
            centerX: box.centerX,
            centerY: box.centerY,
            elevation: box.elevation,
            width: box.width,
            depth: box.depth,
            height: box.height,
            color: widget.selectionColor,
            rotationDeg: box.rotationDeg,
            levelId: box.levelId,
          )
        : box;
    final mesh = _meshFor(renderBox);
    return SceneMesh(
      key: ValueKey(box.id),
      name: box.id,
      geometry: mesh.geometry,
      material: mesh.material,
      position: _toRendererPosition(box),
      rotation: vm.Quaternion.axisAngle(
        vm.Vector3(0, 1, 0),
        box.rotationDeg * math.pi / 180,
      ),
      components: [
        SemanticsComponent(
          label: box.label,
          button: true,
          onTap: () => widget.onNodeSelected?.call(box.id),
        ),
      ],
    );
  }

  Widget _assetNode(DigitSceneAsset asset) {
    asset.validated();
    final fallback = _meshFor(
      DigitSceneBox(
        id: asset.id,
        label: asset.label,
        centerX: asset.centerX,
        centerY: asset.centerY,
        elevation: asset.elevation,
        width: asset.fallbackWidth,
        depth: asset.fallbackDepth,
        height: asset.fallbackHeight,
        color: asset.fallbackColor,
      ),
    );
    final fallbackMesh = SceneMesh(
      geometry: fallback.geometry,
      material: fallback.material,
      position: vm.Vector3(0, asset.fallbackHeight / 2, 0),
    );
    return SceneModel(
      asset.assetPath,
      key: ValueKey('asset-${asset.id}'),
      name: asset.id,
      position: vm.Vector3(asset.centerX, asset.elevation, -asset.centerY),
      scale: vm.Vector3(asset.scaleX, asset.scaleZ, asset.scaleY),
      components: [
        SemanticsComponent(
          label: asset.label,
          button: true,
          onTap: () => widget.onNodeSelected?.call(asset.id),
        ),
      ],
      placeholder: (_) => fallbackMesh,
      error: (_, __) => fallbackMesh,
    );
  }

  PerspectiveCamera _camera() {
    final horizontal = _distance * math.cos(_elevation);
    final position = vm.Vector3(
      _target.x + horizontal * math.sin(_azimuth),
      _target.y + _distance * math.sin(_elevation),
      _target.z + horizontal * math.cos(_azimuth),
    );
    return PerspectiveCamera(position: position, target: _target);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointerDownPositions.isNotEmpty) _multiPointerGesture = true;
    _pointerDownPositions[event.pointer] = event.localPosition;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final down = _pointerDownPositions.remove(event.pointer);
    if (!_multiPointerGesture &&
        down != null &&
        (event.localPosition - down).distance <= 8) {
      _pickNode(event.localPosition);
    }
    if (_pointerDownPositions.isEmpty) _multiPointerGesture = false;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _pointerDownPositions.remove(event.pointer);
    if (_pointerDownPositions.isEmpty) _multiPointerGesture = false;
  }

  void _pickNode(Offset position) {
    final scene = _scene;
    final size = _viewportSize;
    if (scene == null || size.isEmpty) return;

    final ray = _camera().screenPointToRay(position, size);
    final hit = scene.raycast(ray);
    if (hit == null) return;

    final id = DigitSceneNodeIdResolver.resolve(hit.node, _liveNodeIds);
    if (id != null) widget.onNodeSelected?.call(id);
  void _handleTapUp(TapUpDetails details, Size viewSize) {
    if (widget.onNodeSelected == null || viewSize.isEmpty) return;

    final rendererRay = _camera().screenPointToRay(
      details.localPosition,
      viewSize,
    );
    final hit = DigitScenePicker.pick(
      ray: DigitRendererRayAdapter.toDigitRay(rendererRay),
      boxes: widget.boxes,
    );
    if (hit != null) widget.onNodeSelected?.call(hit.nodeId);
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final previous = _lastFocalPoint;
    _lastFocalPoint = details.focalPoint;
    if (previous == null) return;
    final delta = details.focalPoint - previous;
    final scaleDelta = details.scale / _lastScale;
    _lastScale = details.scale;
    setState(() {
      if (details.pointerCount > 1) {
        _distance = (_distance / scaleDelta.clamp(0.5, 2.0))
            .clamp(1.0, 100000.0)
            .toDouble();
      } else {
        _azimuth -= delta.dx * 0.008;
        _elevation = (_elevation + delta.dy * 0.008)
            .clamp(0.08, math.pi / 2 - 0.08)
            .toDouble();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _validateSceneHierarchy();
    final validBoxes = widget.boxes.map((box) => box.validated()).toList(growable: false);
    final validAssets = widget.assets.map((asset) => asset.validated()).toList(growable: false);
    final ids = <String>{};
    for (final id in [
      ...validBoxes.map((box) => box.id),
      ...validAssets.map((asset) => asset.id),
    ]) {
      if (!ids.add(id)) {
        throw ArgumentError.value(id, 'id', 'Scene node IDs must be unique across boxes and assets.');
      }
    }
    if (_visibleBoxes.isEmpty && _visibleAssets.isEmpty &&
        (!widget.showLevelFloors || _visibleLevels.isEmpty)) {
      return ColoredBox(
        color: widget.backgroundColor,
        child: const Center(child: Text('No 3D objects to display')),
      );
    }

    return ColoredBox(
      color: widget.backgroundColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _viewportSize = constraints.biggest;
          return Listener(
            onPointerDown: _handlePointerDown,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                setState(() {
                  _distance = (_distance * (event.scrollDelta.dy > 0 ? 1.1 : 0.9))
                      .clamp(1.0, 100000.0).toDouble();
                });
              }
            },
            child: GestureDetector(
              onScaleStart: (_) {
                _lastFocalPoint = null;
                _lastScale = 1;
              },
              onScaleUpdate: _handleScaleUpdate,
              onScaleEnd: (_) {
                _lastFocalPoint = null;
                _lastScale = 1;
              },
              child: SceneView.declarative(
                renderMode: SceneRenderMode.onDemand,
                settleFrames: 2,
                cameraBuilder: (_) => _camera(),
                children: _sceneNodes(),
              ),
            ),
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewSize = Size(
              constraints.maxWidth,
              constraints.maxHeight,
            );
            return GestureDetector(
              onTapUp: (details) => _handleTapUp(details, viewSize),
              onScaleStart: (_) {
                _lastFocalPoint = null;
                _lastScale = 1;
              },
              onScaleUpdate: _handleScaleUpdate,
              onScaleEnd: (_) {
                _lastFocalPoint = null;
                _lastScale = 1;
              },
              child: SceneView.declarative(
                cameraBuilder: (_) => _camera(),
                children: _sceneNodes(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SceneScopeCapture extends StatelessWidget {
  const _SceneScopeCapture({required this.onScene});

  final ValueChanged<Scene> onScene;

  @override
  Widget build(BuildContext context) {
    onScene(SceneScope.of(context));
    return const SizedBox.shrink();
  }
}

final class _CachedMesh {
  const _CachedMesh({
    required this.width,
    required this.depth,
    required this.height,
    required this.color,
    required this.geometry,
    required this.material,
  });

  final double width;
  final double depth;
  final double height;
  final int color;
  final Geometry geometry;
  final Material material;

  bool matches(DigitSceneBox box) =>
      width == box.width &&
      depth == box.depth &&
      height == box.height &&
      color == box.color;
}

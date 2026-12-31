import 'dart:convert';

import 'package:alhambra_digit_core/digit_core.dart';

import 'digit_studio_document_adapter.dart';

const _reservedSpatialRootMetadataFields = <String>{'id', 'elements'};

const _reservedSpatialNodeMetadataFields = <String>{
  'id',
  'typeId',
  'label',
  'position',
  'size',
  'rotationDeg',
  'pivotX',
  'pivotY',
  'parentId',
  'locked',
  'visible',
  'domainEntityId',
  'groupId',
  'kindVersion',
  'properties',
  'status',
};

/// Versioned Studio metadata that is not part of the canonical spatial model.
///
/// Hierarchy, geometry, visibility, locks, entity references and extension
/// properties owned by Core are deliberately excluded. Runtime [status] is
/// extracted separately during migration and is never included in this
/// design-time snapshot or its undo history.
final class DigitStudioSpatialSidecar {
  DigitStudioSpatialSidecar({
    Map<String, Object?> rootMetadata = const {},
    Map<String, Map<String, Object?>> nodeMetadata = const {},
  })  : rootMetadata = _freezeObjectMap(rootMetadata),
        nodeMetadata = _freezeNodeMetadata(nodeMetadata) {
    if (this.rootMetadata.keys.any(_reservedSpatialRootMetadataFields.contains)) {
      throw ArgumentError('Studio sidecar cannot override spatial root fields.');
    }
    for (final metadata in this.nodeMetadata.values) {
      if (metadata.keys.any(_reservedSpatialNodeMetadataFields.contains)) {
        throw ArgumentError('Studio sidecar cannot override Core-owned node fields.');
      }
    }
  }

  final Map<String, Object?> rootMetadata;
  final Map<String, Map<String, Object?>> nodeMetadata;

  DigitStudioSpatialSidecar copyWith({
    Map<String, Object?>? rootMetadata,
    Map<String, Map<String, Object?>>? nodeMetadata,
  }) =>
      DigitStudioSpatialSidecar(
        rootMetadata: rootMetadata ?? this.rootMetadata,
        nodeMetadata: nodeMetadata ?? this.nodeMetadata,
      );
}

/// A v2 spatial document paired with versioned, non-spatial Studio metadata.
final class DigitStudioSpatialSnapshot {
  DigitStudioSpatialSnapshot({
    required this.document,
    required this.sidecar,
  }) {
    final ids = document.nodes.map((node) => node.id).toSet();
    if (!ids.containsAll(sidecar.nodeMetadata.keys)) {
      throw ArgumentError(
        'Studio sidecar metadata may only reference nodes in its document.',
      );
    }
  }

  final DigitSpatialDocument document;
  final DigitStudioSpatialSidecar sidecar;

  DigitStudioSpatialSnapshot withDocument(DigitSpatialDocument next) {
    if (next.id != document.id) {
      throw ArgumentError('A spatial Studio snapshot cannot change document identity.');
    }
    if (next.coordinateFrame != document.coordinateFrame) {
      throw ArgumentError('A spatial Studio snapshot cannot change coordinate frame.');
    }
    return DigitStudioSpatialSnapshot(document: next, sidecar: sidecar);
  }

  DigitStudioSpatialSnapshot withSidecar(DigitStudioSpatialSidecar next) =>
      DigitStudioSpatialSnapshot(document: document, sidecar: next);
}

/// Result of explicitly migrating a legacy Studio document into spatial v2.
///
/// Runtime statuses are returned separately. They are not placed in the
/// design-time sidecar and must be managed by the runtime/host projection.
final class DigitStudioSpatialMigrationResult {
  DigitStudioSpatialMigrationResult({
    required this.snapshot,
    required Map<String, Object?> runtimeStatusByNodeId,
  }) : runtimeStatusByNodeId = _freezeObjectMap(runtimeStatusByNodeId);

  final DigitStudioSpatialSnapshot snapshot;
  final Map<String, Object?> runtimeStatusByNodeId;
}

/// Explicit bridge from the legacy paired Studio document into spatial v2.
///
/// The existing [DigitStudioDocumentAdapter] and planar editor session remain
/// unchanged. This migration is opt-in and never changes legacy persistence.
abstract final class DigitStudioSpatialMigration {
  static const _coreElementFields = _reservedSpatialNodeMetadataFields;
  static const _rootCoreFields = _reservedSpatialRootMetadataFields;

  /// Lifts validated legacy [parentId] values into the v2 document hierarchy.
  ///
  /// The caller must choose the coordinate frame and unit. Invalid, dangling,
  /// self-referential or cyclic legacy hierarchy is rejected by the v2 model;
  /// no automatic repair or inferred parent is performed.
  static DigitStudioSpatialMigrationResult fromLegacy({
    required DigitStudioDocument legacy,
    required DigitSpatialCoordinateFrame coordinateFrame,
  }) {
    final legacyJson = legacy.toStudioJson();
    final base = migrateDigitDocumentV1ToSpatialV2(
      legacy.document,
      coordinateFrame: coordinateFrame,
    );
    final rawElements = legacyJson['elements'];
    if (rawElements is! List) {
      throw const FormatException('Legacy Studio elements must be an array.');
    }

    final rawById = <String, Map<String, Object?>>{};
    final parentIds = <String, String?>{};
    final runtimeStatus = <String, Object?>{};
    final nodeMetadata = <String, Map<String, Object?>>{};

    for (final raw in rawElements) {
      if (raw is! Map) {
        throw const FormatException('Each legacy Studio element must be an object.');
      }
      final element = _stringObjectMap(raw);
      final id = element['id'];
      if (id is! String || id.trim().isEmpty) {
        throw const FormatException('Every legacy Studio element requires a nonblank id.');
      }
      if (rawById.containsKey(id)) {
        throw FormatException('Duplicate legacy Studio element id: $id');
      }
      rawById[id] = element;

      final rawParent = element['parentId'];
      if (rawParent != null && rawParent is! String) {
        throw FormatException('Legacy parentId for "$id" must be a string or null.');
      }
      parentIds[id] = rawParent as String?;

      if (element.containsKey('status')) {
        runtimeStatus[id] = _copyJsonValue(element['status']);
      }
      final metadata = <String, Object?>{
        for (final entry in element.entries)
          if (!_coreElementFields.contains(entry.key))
            entry.key: _copyJsonValue(entry.value),
      };
      if (metadata.isNotEmpty) nodeMetadata[id] = metadata;
    }

    final baseById = {for (final node in base.nodes) node.id: node};
    if (rawById.keys.toSet().difference(baseById.keys.toSet()).isNotEmpty ||
        baseById.keys.toSet().difference(rawById.keys.toSet()).isNotEmpty) {
      throw const FormatException(
        'Legacy Studio element IDs do not match the decoded Core document.',
      );
    }

    final spatialNodes = base.nodes.map((node) {
      return DigitSpatialNode(
        id: node.id,
        kind: node.kind,
        kindVersion: node.kindVersion,
        domainEntityId: node.domainEntityId,
        name: node.name,
        groupId: node.groupId,
        isVisible: node.isVisible,
        isLocked: node.isLocked,
        parentId: parentIds[node.id],
        geometry: node.geometry,
        properties: node.properties,
      );
    }).toList(growable: false);

    // The v2 constructor validates the entire imported graph, including
    // unknown parents, self-parenting and cycles, before a snapshot is exposed.
    final document = DigitSpatialDocument(
      id: base.id,
      coordinateFrame: coordinateFrame,
      nodes: spatialNodes,
    );
    final rootMetadata = <String, Object?>{
      for (final entry in legacyJson.entries)
        if (!_rootCoreFields.contains(entry.key))
          entry.key: _copyJsonValue(entry.value),
    };
    return DigitStudioSpatialMigrationResult(
      snapshot: DigitStudioSpatialSnapshot(
        document: document,
        sidecar: DigitStudioSpatialSidecar(
          rootMetadata: rootMetadata,
          nodeMetadata: nodeMetadata,
        ),
      ),
      runtimeStatusByNodeId: runtimeStatus,
    );
  }
}

/// Codec for Studio's non-spatial sidecar, stored alongside the Core v2 codec.
abstract final class DigitStudioSpatialSidecarCodec {
  static const schema = 'alhambra.digit.studio-spatial-sidecar';
  static const schemaVersion = 1;

  static Map<String, Object?> encode(DigitStudioSpatialSnapshot snapshot) => {
        'schema': schema,
        'schemaVersion': schemaVersion,
        'documentId': snapshot.document.id,
        'rootMetadata': _copyObjectMap(snapshot.sidecar.rootMetadata),
        'nodeMetadata': {
          for (final entry in snapshot.sidecar.nodeMetadata.entries)
            entry.key: _copyObjectMap(entry.value),
        },
      };

  static String encodeString(
    DigitStudioSpatialSnapshot snapshot, {
    bool pretty = false,
  }) {
    final value = encode(snapshot);
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(value)
        : jsonEncode(value);
  }

  static DigitStudioSpatialSnapshot decode(
    Map<String, Object?> source, {
    required DigitSpatialDocument document,
  }) {
    if (source['schema'] != schema) {
      throw FormatException('Expected Studio sidecar schema $schema.');
    }
    if (source['schemaVersion'] != schemaVersion) {
      throw UnsupportedError(
        'Unsupported Studio sidecar version: ${source['schemaVersion']}',
      );
    }
    if (source['documentId'] != document.id) {
      throw ArgumentError('Studio sidecar document identity does not match.');
    }
    final rawRoot = source['rootMetadata'];
    final rawNodes = source['nodeMetadata'];
    if (rawRoot is! Map || rawNodes is! Map) {
      throw const FormatException(
        'Studio sidecar rootMetadata and nodeMetadata must be objects.',
      );
    }
    final nodes = <String, Map<String, Object?>>{};
    for (final entry in rawNodes.entries) {
      if (entry.key is! String || entry.value is! Map) {
        throw const FormatException('Studio node metadata must be keyed objects.');
      }
      nodes[entry.key as String] = _stringObjectMap(entry.value as Map);
    }
    return DigitStudioSpatialSnapshot(
      document: document,
      sidecar: DigitStudioSpatialSidecar(
        rootMetadata: _stringObjectMap(rawRoot),
        nodeMetadata: nodes,
      ),
    );
  }

  static DigitStudioSpatialSnapshot decodeString(
    String source, {
    required DigitSpatialDocument document,
  }) {
    final value = jsonDecode(source);
    if (value is! Map) {
      throw const FormatException('Studio sidecar must be a JSON object.');
    }
    return decode(_stringObjectMap(value), document: document);
  }
}

/// One paired history for the v2 spatial document and Studio design metadata.
///
/// Runtime status is intentionally not owned here. Revisions are session
/// revisions, since the renderer-neutral v2 document itself is revision-free.
final class DigitStudioSpatialEditorSession {
  DigitStudioSpatialEditorSession._(this._snapshot);

  DigitStudioSpatialSnapshot _snapshot;
  final List<DigitStudioSpatialSnapshot> _undo = [];
  final List<DigitStudioSpatialSnapshot> _redo = [];
  int _revision = 0;

  factory DigitStudioSpatialEditorSession.open(
    DigitStudioSpatialSnapshot snapshot,
  ) =>
      DigitStudioSpatialEditorSession._(snapshot);

  DigitStudioSpatialSnapshot get snapshot => _snapshot;
  DigitSpatialDocument get document => _snapshot.document;
  int get revision => _revision;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  DigitStudioSpatialSnapshot commit(
    DigitStudioSpatialSnapshot next, {
    required int expectedRevision,
  }) {
    _checkRevision(expectedRevision);
    if (next.document.id != document.id) {
      throw ArgumentError('A Studio spatial session cannot change document identity.');
    }
    if (next.document.coordinateFrame != document.coordinateFrame) {
      throw ArgumentError('A Studio spatial session cannot change coordinate frame.');
    }
    _undo.add(_snapshot);
    _redo.clear();
    _snapshot = next;
    _revision++;
    return _snapshot;
  }

  DigitStudioSpatialSnapshot commitDocument(
    DigitSpatialDocument next, {
    required int expectedRevision,
  }) =>
      commit(_snapshot.withDocument(next), expectedRevision: expectedRevision);

  DigitStudioSpatialSnapshot commitSidecar(
    DigitStudioSpatialSidecar next, {
    required int expectedRevision,
  }) =>
      commit(_snapshot.withSidecar(next), expectedRevision: expectedRevision);

  DigitStudioSpatialSnapshot undo() {
    if (!canUndo) return _snapshot;
    _redo.add(_snapshot);
    _snapshot = _undo.removeLast();
    _revision++;
    return _snapshot;
  }

  DigitStudioSpatialSnapshot redo() {
    if (!canRedo) return _snapshot;
    _undo.add(_snapshot);
    _snapshot = _redo.removeLast();
    _revision++;
    return _snapshot;
  }

  void _checkRevision(int expectedRevision) {
    if (expectedRevision != _revision) {
      throw StateError(
        'Stale spatial Studio operation: expected revision $expectedRevision, '
        'current revision is $_revision.',
      );
    }
  }
}

Map<String, Object?> _copyObjectMap(Map<String, Object?> source) =>
    _stringObjectMap(jsonDecode(jsonEncode(source)) as Map);

Map<String, Object?> _freezeObjectMap(Map<String, Object?> source) =>
    Map.unmodifiable({
      for (final entry in source.entries)
        entry.key: _freezeJsonValue(_copyJsonValue(entry.value)),
    });

Map<String, Map<String, Object?>> _freezeNodeMetadata(
  Map<String, Map<String, Object?>> source,
) =>
    Map.unmodifiable({
      for (final entry in source.entries)
        entry.key: _freezeObjectMap(entry.value),
    });

Object? _freezeJsonValue(Object? value) {
  if (value is Map) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw const FormatException('JSON object keys must be strings.');
      }
      result[entry.key as String] = _freezeJsonValue(entry.value);
    }
    return Map.unmodifiable(result);
  }
  if (value is List) {
    return List.unmodifiable(value.map(_freezeJsonValue));
  }
  return value;
}

Map<String, Object?> _stringObjectMap(Map source) {
  final result = <String, Object?>{};
  for (final entry in source.entries) {
    if (entry.key is! String) {
      throw const FormatException('JSON object keys must be strings.');
    }
    result[entry.key as String] = _copyJsonValue(entry.value);
  }
  return Map.unmodifiable(result);
}

Object? _copyJsonValue(Object? value) =>
    jsonDecode(jsonEncode(value)) as Object?;

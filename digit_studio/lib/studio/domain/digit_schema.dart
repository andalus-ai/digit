import 'geometry.dart';
import 'layout_element.dart';

/// The complete, serializable state of one layout: which domain it targets,
/// the canvas dimensions/grid, and every placed element. This is exactly
/// what `StudioController.exportJson()` / `.importJson()` read and write,
/// and what `schema/layout-schema.schema.json` formally documents.
class LayoutSchema {
  final String id;
  final String name;

  /// Id of the `DomainPreset` this layout was authored against, e.g.
  /// `'warehouse'`, `'parking'`, `'restaurant'`, `'office'`, `'port_terminal'`.
  final String domainType;

  final Size2D canvasSize;
  final double gridSize;
  final List<LayoutElement> elements;
  final DateTime updatedAt;

  const LayoutSchema({
    required this.id,
    required this.name,
    required this.domainType,
    required this.canvasSize,
    required this.gridSize,
    required this.elements,
    required this.updatedAt,
  });

  factory LayoutSchema.empty({
    required String domainType,
    required Size2D canvasSize,
    required double gridSize,
    String? name,
  }) {
    return LayoutSchema(
      id: 'layout-${DateTime.now().millisecondsSinceEpoch}',
      name: name ?? 'Untitled Layout',
      domainType: domainType,
      canvasSize: canvasSize,
      gridSize: gridSize,
      elements: const [],
      updatedAt: DateTime.now(),
    );
  }

  LayoutElement? element(String id) {
    for (final e in elements) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<LayoutElement> childrenOf(String parentId) =>
      elements.where((e) => e.parentId == parentId).toList(growable: false);

  LayoutSchema copyWith({
    String? id,
    String? name,
    String? domainType,
    Size2D? canvasSize,
    double? gridSize,
    List<LayoutElement>? elements,
    DateTime? updatedAt,
  }) {
    return LayoutSchema(
      id: id ?? this.id,
      name: name ?? this.name,
      domainType: domainType ?? this.domainType,
      canvasSize: canvasSize ?? this.canvasSize,
      gridSize: gridSize ?? this.gridSize,
      elements: elements ?? this.elements,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Adds [element], or replaces the existing element with the same id.
  LayoutSchema upsertElement(LayoutElement element) {
    final next = [
      for (final e in elements)
        if (e.id != element.id) e,
      element,
    ];
    return copyWith(elements: next, updatedAt: DateTime.now());
  }

  /// Removes [id] and cascades to every descendant (e.g. removing a rack
  /// also removes its bays; removing a table also removes its chairs).
  LayoutSchema removeElement(String id) {
    final toRemove = <String>{id};
    var changed = true;
    while (changed) {
      changed = false;
      for (final e in elements) {
        if (e.parentId != null && toRemove.contains(e.parentId) && !toRemove.contains(e.id)) {
          toRemove.add(e.id);
          changed = true;
        }
      }
    }
    return copyWith(
      elements: elements.where((e) => !toRemove.contains(e.id)).toList(),
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'domainType': domainType,
        'canvasSize': canvasSize.toJson(),
        'gridSize': gridSize,
        'updatedAt': updatedAt.toIso8601String(),
        'elements': elements.map((e) => e.toJson()).toList(),
      };

  factory LayoutSchema.fromJson(Map<String, dynamic> json) {
    return LayoutSchema(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Untitled Layout',
      domainType: json['domainType'] as String,
      canvasSize: Size2D.fromJson(json['canvasSize'] as Map<String, dynamic>),
      gridSize: (json['gridSize'] as num?)?.toDouble() ?? 1.0,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      elements: (json['elements'] as List<dynamic>? ?? const [])
          .map((e) => LayoutElement.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

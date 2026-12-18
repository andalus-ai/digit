import 'element_status.dart';
import 'geometry.dart';

/// One placed item on the layout: a rack, a parking spot, a table, a
/// crane, and so on. *Which* kind of item it is comes entirely from
/// [typeId], resolved against the active domain's `ElementTypeDef`
/// (see `domain_preset.dart`) — this class has no domain-specific fields
/// of its own, which is what lets a single Studio serve every domain.
class DigitElement {
  final String id;
  final String typeId;
  final String label;
  final Point2D position;
  final double rotationDeg;
  final Size2D size;

  /// Id of a containing element, e.g. a bay's parent rack, or a chair's
  /// parent table. Set once at creation time; reparenting is out of scope
  /// for this version.
  final String? parentId;

  final ElementStatus status;

  /// When true, the element ignores move/resize/rotate (from the canvas,
  /// the Inspector, and keyboard nudging alike) until unlocked. Purely a
  /// design-time authoring aid — it has no bearing on Operate mode.
  final bool locked;

  /// Free-form, domain-specific data (e.g. `{'seats': 4}`). Kept generic
  /// so new domains never require a new `LayoutElement` subclass.
  final Map<String, dynamic> properties;

  const LayoutElement({
    required this.id,
    required this.typeId,
    required this.label,
    required this.position,
    required this.size,
    this.rotationDeg = 0,
    this.parentId,
    this.status = ElementStatus.available,
    this.locked = false,
    this.properties = const {},
  });

  LayoutElement copyWith({
    String? label,
    Point2D? position,
    double? rotationDeg,
    Size2D? size,
    ElementStatus? status,
    bool? locked,
    Map<String, dynamic>? properties,
  }) {
    return LayoutElement(
      id: id,
      typeId: typeId,
      label: label ?? this.label,
      position: position ?? this.position,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      size: size ?? this.size,
      parentId: parentId,
      status: status ?? this.status,
      locked: locked ?? this.locked,
      properties: properties ?? this.properties,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'typeId': typeId,
        'label': label,
        'position': position.toJson(),
        'rotationDeg': rotationDeg,
        'size': size.toJson(),
        if (parentId != null) 'parentId': parentId,
        'status': status.name,
        'locked': locked,
        'properties': properties,
      };

  factory LayoutElement.fromJson(Map<String, dynamic> json) {
    return LayoutElement(
      id: json['id'] as String,
      typeId: json['typeId'] as String,
      label: json['label'] as String? ?? '',
      position: Point2D.fromJson(json['position'] as Map<String, dynamic>),
      rotationDeg: (json['rotationDeg'] as num?)?.toDouble() ?? 0,
      size: Size2D.fromJson(json['size'] as Map<String, dynamic>),
      parentId: json['parentId'] as String?,
      status: ElementStatus.fromName(json['status'] as String? ?? 'available'),
      locked: json['locked'] as bool? ?? false,
      properties: Map<String, dynamic>.from(json['properties'] as Map? ?? const {}),
    );
  }
}

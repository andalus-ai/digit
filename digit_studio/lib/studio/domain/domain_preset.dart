import 'element_status.dart';
import 'geometry.dart';

enum ElementShape { rectangle, circle }

/// Declarative definition of one kind of element a domain's palette offers
/// (e.g. "rack", "parking_spot", "table_4"). Purely descriptive — it knows
/// nothing about how it is colored or drawn; see
/// `presentation/theme/element_visuals.dart` for that. Keeping rendering
/// concerns out of this class is what keeps the domain layer independent
/// of Flutter (dependency inversion between domain and presentation).
class ElementTypeDef {
  final String id;
  final String label;
  final String category;
  final ElementShape shape;
  final Size2D defaultSize;
  final bool isContainer;
  final ElementStatus defaultStatus;

  const ElementTypeDef({
    required this.id,
    required this.label,
    required this.category,
    required this.shape,
    required this.defaultSize,
    this.isContainer = false,
    this.defaultStatus = ElementStatus.available,
  });
}

/// A named catalogue of element types plus sensible canvas defaults for one
/// digital-twin domain.
class DomainPreset {
  final String id;
  final String label;
  final Size2D defaultCanvasSize;
  final double defaultGridSize;
  final List<ElementTypeDef> elementTypes;

  const DomainPreset({
    required this.id,
    required this.label,
    required this.defaultCanvasSize,
    required this.defaultGridSize,
    required this.elementTypes,
  });

  ElementTypeDef? typeById(String typeId) {
    for (final type in elementTypes) {
      if (type.id == typeId) return type;
    }
    return null;
  }
}

/// Element types shared across every domain (structural elements). Kept as
/// a separate constant so each [DomainPreset] can compose it in rather than
/// repeating the same three definitions five times.
const List<ElementTypeDef> commonElementTypes = [
  ElementTypeDef(
    id: 'zone',
    label: 'Zone',
    category: 'Structure',
    shape: ElementShape.rectangle,
    defaultSize: Size2D(5, 5),
    isContainer: true,
  ),
  ElementTypeDef(
    id: 'wall',
    label: 'Wall',
    category: 'Structure',
    shape: ElementShape.rectangle,
    defaultSize: Size2D(4, 0.2),
  ),
  ElementTypeDef(
    id: 'door',
    label: 'Door',
    category: 'Structure',
    shape: ElementShape.rectangle,
    defaultSize: Size2D(1, 0.2),
  ),
];

/// Registry of built-in domain presets. Adding a new domain to the Studio
/// means adding a new [DomainPreset] here (and, optionally, a matching
/// `LayoutGenerator`) — nothing else in the Studio has to change. This is
/// the open/closed principle in practice: the palette, canvas, inspector
/// and JSON codec are all written against `DomainPreset`/`ElementTypeDef`,
/// never against a hardcoded list of domains.
class DomainPresets {
  DomainPresets._();

  static const DomainPreset portTerminal = DomainPreset(
    id: 'port_terminal',
    label: 'Port Terminal',
    defaultCanvasSize: Size2D(120, 80),
    defaultGridSize: 2,
    elementTypes: [
      ...commonElementTypes,
      ElementTypeDef(
        id: 'yard_block',
        label: 'Yard Block',
        category: 'Yard',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(40, 20),
        isContainer: true,
      ),
      ElementTypeDef(
        id: 'container_slot',
        label: 'Container Slot',
        category: 'Yard',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(6, 2.5),
      ),
      ElementTypeDef(
        id: 'crane',
        label: 'Quay Crane',
        category: 'Equipment',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(8, 8),
      ),
      ElementTypeDef(
        id: 'berth',
        label: 'Berth',
        category: 'Waterfront',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(30, 10),
      ),
      ElementTypeDef(
        id: 'gate',
        label: 'Gate',
        category: 'Structure',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(6, 3),
      ),
    ],
  );

  static const DomainPreset warehouse = DomainPreset(
    id: 'warehouse',
    label: 'Warehouse',
    defaultCanvasSize: Size2D(60, 40),
    defaultGridSize: 1,
    elementTypes: [
      ...commonElementTypes,
      ElementTypeDef(
        id: 'rack',
        label: 'Rack',
        category: 'Storage',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(10, 1.2),
        isContainer: true,
      ),
      ElementTypeDef(
        id: 'bay',
        label: 'Bay',
        category: 'Storage',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(1, 1),
      ),
      ElementTypeDef(
        id: 'dock',
        label: 'Loading Dock',
        category: 'Logistics',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(4, 3),
      ),
      ElementTypeDef(
        id: 'charging_station',
        label: 'Charging Station',
        category: 'Equipment',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(2, 2),
      ),
    ],
  );

  static const DomainPreset parking = DomainPreset(
    id: 'parking',
    label: 'Parking',
    defaultCanvasSize: Size2D(60, 40),
    defaultGridSize: 1,
    elementTypes: [
      ...commonElementTypes,
      ElementTypeDef(
        id: 'parking_spot',
        label: 'Parking Spot',
        category: 'Spots',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(2.5, 5),
      ),
      ElementTypeDef(
        id: 'accessible_spot',
        label: 'Accessible Spot',
        category: 'Spots',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(2.5, 5),
      ),
      ElementTypeDef(
        id: 'barrier_gate',
        label: 'Barrier Gate',
        category: 'Structure',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(3, 0.5),
      ),
    ],
  );

  static const DomainPreset restaurant = DomainPreset(
    id: 'restaurant',
    label: 'Restaurant',
    defaultCanvasSize: Size2D(30, 20),
    defaultGridSize: 0.5,
    elementTypes: [
      ...commonElementTypes,
      ElementTypeDef(
        id: 'table_2',
        label: 'Table (2)',
        category: 'Seating',
        shape: ElementShape.circle,
        defaultSize: Size2D(1, 1),
      ),
      ElementTypeDef(
        id: 'table_4',
        label: 'Table (4)',
        category: 'Seating',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(1.2, 1.2),
      ),
      ElementTypeDef(
        id: 'table_6',
        label: 'Table (6)',
        category: 'Seating',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(1.8, 1.2),
      ),
      ElementTypeDef(
        id: 'chair',
        label: 'Chair',
        category: 'Seating',
        shape: ElementShape.circle,
        defaultSize: Size2D(0.45, 0.45),
      ),
      ElementTypeDef(
        id: 'bar_counter',
        label: 'Bar Counter',
        category: 'Service',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(5, 1),
      ),
    ],
  );

  static const DomainPreset office = DomainPreset(
    id: 'office',
    label: 'Office',
    defaultCanvasSize: Size2D(30, 20),
    defaultGridSize: 0.5,
    elementTypes: [
      ...commonElementTypes,
      ElementTypeDef(
        id: 'desk',
        label: 'Desk',
        category: 'Workspace',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(1.4, 0.7),
      ),
      ElementTypeDef(
        id: 'meeting_room',
        label: 'Meeting Room',
        category: 'Rooms',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(5, 4),
        isContainer: true,
      ),
      ElementTypeDef(
        id: 'phone_booth',
        label: 'Phone Booth',
        category: 'Rooms',
        shape: ElementShape.rectangle,
        defaultSize: Size2D(1, 1),
      ),
      ElementTypeDef(
        id: 'chair',
        label: 'Chair',
        category: 'Workspace',
        shape: ElementShape.circle,
        defaultSize: Size2D(0.45, 0.45),
      ),
    ],
  );

  static const List<DomainPreset> all = [portTerminal, warehouse, parking, restaurant, office];

  static DomainPreset byId(String id) {
    for (final preset in all) {
      if (preset.id == id) return preset;
    }
    return warehouse;
  }
}

import 'package:flutter/material.dart';

import '../../domain/element_status.dart';

/// Maps a `typeId` (from `ElementTypeDef`/`LayoutElement`) or an
/// [ElementStatus] to a color/icon. Kept entirely separate from the domain
/// layer so the domain model never depends on Flutter's rendering types —
/// only this presentation-layer file knows about `Color`/`IconData`.
class ElementVisuals {
  ElementVisuals._();

  static const Map<String, Color> _typeColors = {
    // common
    'zone': Color(0xFF2196F3),
    'wall': Color(0xFF757575),
    'door': Color(0xFF8D6E63),
    // warehouse
    'rack': Color(0xFF8D6E63),
    'bay': Color(0xFFFFB300),
    'dock': Color(0xFF7B1FA2),
    'charging_station': Color(0xFF43A047),
    // parking
    'parking_spot': Color(0xFF1E88E5),
    'accessible_spot': Color(0xFF00ACC1),
    'barrier_gate': Color(0xFFE53935),
    // restaurant
    'table_2': Color(0xFF6D4C41),
    'table_4': Color(0xFF6D4C41),
    'table_6': Color(0xFF6D4C41),
    'chair': Color(0xFFA1887F),
    'bar_counter': Color(0xFF37474F),
    // office
    'desk': Color(0xFF546E7A),
    'meeting_room': Color(0xFF1E88E5),
    'phone_booth': Color(0xFF8E24AA),
    // port terminal
    'yard_block': Color(0xFF4E342E),
    'container_slot': Color(0xFFFB8C00),
    'crane': Color(0xFFFB8C00),
    'berth': Color(0xFF3949AB),
  };

  static const Map<String, IconData> _typeIcons = {
    'rack': Icons.inventory_2_outlined,
    'dock': Icons.local_shipping_outlined,
    'charging_station': Icons.bolt_outlined,
    'parking_spot': Icons.local_parking_outlined,
    'accessible_spot': Icons.accessible_outlined,
    'barrier_gate': Icons.block_outlined,
    'table_2': Icons.table_restaurant_outlined,
    'table_4': Icons.table_restaurant_outlined,
    'table_6': Icons.table_restaurant_outlined,
    'chair': Icons.chair_outlined,
    'bar_counter': Icons.local_bar_outlined,
    'desk': Icons.desk_outlined,
    'meeting_room': Icons.meeting_room_outlined,
    'phone_booth': Icons.call_outlined,
    'yard_block': Icons.grid_view_outlined,
    'crane': Icons.precision_manufacturing_outlined,
    'berth': Icons.anchor_outlined,
    'door': Icons.door_front_door_outlined,
    'wall': Icons.horizontal_rule,
    'zone': Icons.crop_free,
  };

  static Color colorFor(String typeId) => _typeColors[typeId] ?? const Color(0xFF90A4AE);

  static IconData? iconFor(String typeId) => _typeIcons[typeId];

  static const Map<ElementStatus, Color> _statusColors = {
    ElementStatus.available: Color(0xFF43A047),
    ElementStatus.occupied: Color(0xFFE53935),
    ElementStatus.reserved: Color(0xFFFFB300),
    ElementStatus.outOfService: Color(0xFF9E9E9E),
    ElementStatus.unknown: Color(0xFF607D8B),
  };

  static Color statusColor(ElementStatus status) => _statusColors[status]!;

  static String statusLabel(ElementStatus status) {
    switch (status) {
      case ElementStatus.available:
        return 'Available';
      case ElementStatus.occupied:
        return 'Occupied';
      case ElementStatus.reserved:
        return 'Reserved';
      case ElementStatus.outOfService:
        return 'Out of service';
      case ElementStatus.unknown:
        return 'Unknown';
    }
  }
}

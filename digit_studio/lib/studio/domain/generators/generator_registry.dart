import '../domain_preset.dart';
import 'digit_generator.dart';
import 'office_generator.dart';
import 'parking_generator.dart';
import 'port_terminal_generator.dart';
import 'restaurant_generator.dart';
import 'warehouse_rack_generator.dart';

/// Resolves the [LayoutGenerator] for a domain id. `StudioController`
/// depends only on the [LayoutGenerator] abstraction obtained here — it
/// never references a concrete generator class — so registering a new
/// domain's generator never requires touching the controller
/// (dependency inversion).
class GeneratorRegistry {
  GeneratorRegistry._();

  static final Map<String, LayoutGenerator> _byDomain = {
    DomainPresets.warehouse.id: const WarehouseRackGenerator(),
    DomainPresets.parking.id: const ParkingLotGenerator(),
    DomainPresets.restaurant.id: const RestaurantFloorGenerator(),
    DomainPresets.office.id: const OfficeFloorGenerator(),
    DomainPresets.portTerminal.id: const PortTerminalYardGenerator(),
  };

  static LayoutGenerator? forDomain(String domainId) => _byDomain[domainId];
}

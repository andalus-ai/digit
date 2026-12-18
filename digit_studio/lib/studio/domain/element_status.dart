/// Operational status of a placed element. Drives the color coding and
/// utilization statistics in the Operation Viewer. A domain is free to
/// ignore statuses that don't apply to a given element type (e.g. a wall
/// simply stays `available`).
enum ElementStatus {
  available,
  occupied,
  reserved,
  outOfService,
  unknown;

  static ElementStatus fromName(String name) {
    return ElementStatus.values.firstWhere(
      (status) => status.name == name,
      orElse: () => ElementStatus.unknown,
    );
  }
}

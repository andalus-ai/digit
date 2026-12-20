/// A point in the 2D layout plane, in meters, with the origin at the
/// canvas's top-left corner. Deliberately independent of Flutter's `Offset`
/// so the domain layer has no rendering-framework dependency.
class Point2D {
  final double x;
  final double y;

  const Point2D(this.x, this.y);

  Point2D copyWith({double? x, double? y}) => Point2D(x ?? this.x, y ?? this.y);

  Point2D operator +(Point2D other) => Point2D(x + other.x, y + other.y);

  /// Rounds this point to the nearest multiple of [gridSize]. Used for
  /// "snap to grid" while dragging/dropping elements.
  Point2D snapped(double gridSize) {
    if (gridSize <= 0) return this;
    return Point2D(
      (x / gridSize).round() * gridSize,
      (y / gridSize).round() * gridSize,
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory Point2D.fromJson(Map<String, dynamic> json) => Point2D(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      );

  @override
  String toString() => 'Point2D($x, $y)';
}

/// The footprint of an element on the layout plane, in meters.
class Size2D {
  final double width;
  final double depth;

  const Size2D(this.width, this.depth);

  Map<String, dynamic> toJson() => {'width': width, 'depth': depth};

  factory Size2D.fromJson(Map<String, dynamic> json) => Size2D(
        (json['width'] as num).toDouble(),
        (json['depth'] as num).toDouble(),
      );

  @override
  String toString() => 'Size2D($width x $depth)';
}

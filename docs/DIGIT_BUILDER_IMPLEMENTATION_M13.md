# Layout Builder M13 — Smart Alignment Guides and Snapping

## Delivered

- Pure-Dart snapping aligns selected bounds' left/center/right and top/center/bottom features to unselected node edges and centers.
- Horizontal and vertical axes snap independently within a configurable world-unit threshold.
- Canvas movement applies grid snapping before alignment snapping.
- Transient vertical and horizontal guides are rendered during a drag and cleared at gesture completion.
- Hosts can disable alignment snapping or configure its threshold.

## Boundaries

Guides are editor feedback only. They do not represent physical clearance,
circulation, accessibility routes, wall/door constraints or Restaurant
placement validation. Those remain Restaurant spatial-service responsibilities.

## Validation status

Core and widget tests were authored but not executed in a Flutter-enabled
checkout. Formatting, package resolution, analysis and tests remain required.

import 'package:flutter/foundation.dart';

/// Immutable host transaction emitted by the shared canvas rotation gesture.
///
/// The selected editor IDs and base revision let a host reject stale selection
/// or document updates. [deltaDegrees] is the shortest signed turn from the
/// starting angle to the final angle. The host owns applying it to its
/// extension-specific transform representation and creating one history entry.
@immutable
class DigitRotationChange {
  DigitRotationChange({
    required Iterable<String> nodeIds,
    required this.baseRevision,
    required this.startDegrees,
    required this.endDegrees,
    required this.isPreview,
  }) : nodeIds = List.unmodifiable(nodeIds) {
    if (this.nodeIds.isEmpty || this.nodeIds.toSet().length != this.nodeIds.length) {
      throw ArgumentError.value(nodeIds, 'nodeIds');
    }
    if (baseRevision < 0) throw ArgumentError.value(baseRevision, 'baseRevision');
    if (!startDegrees.isFinite || !endDegrees.isFinite) {
      throw ArgumentError('Rotation angles must be finite.');
    }
  }

  final List<String> nodeIds;
  final int baseRevision;
  final double startDegrees;
  final double endDegrees;
  final bool isPreview;

  double get deltaDegrees {
    var delta = (endDegrees - startDegrees) % 360;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;
    return delta;
  }

  bool get isNoOp => deltaDegrees.abs() < 0.000001;
}


/// Backward-compatible transaction name for existing editor consumers.
typedef LayoutRotationChange = DigitRotationChange;

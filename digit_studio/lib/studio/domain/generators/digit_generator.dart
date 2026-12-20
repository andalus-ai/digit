import '../layout_schema.dart';

enum GeneratorParamType { integer, decimal }

/// One numeric input a [LayoutGenerator] needs, used to build the
/// "Auto-generate" dialog form dynamically instead of hand-coding a form
/// per domain.
class GeneratorParam {
  final String key;
  final String label;
  final GeneratorParamType type;
  final num defaultValue;
  final num min;
  final num max;

  const GeneratorParam({
    required this.key,
    required this.label,
    required this.type,
    required this.defaultValue,
    this.min = 0,
    this.max = 1000,
  });
}

/// Strategy interface for procedurally generating a [LayoutSchema].
///
/// Each domain contributes its own generator (rack aisles, parking rows,
/// dining floors, ...); the Studio's controller, dialog and registry never
/// need to know how any specific layout is produced. New domains extend
/// the system by adding a new implementation, never by modifying this
/// interface or its callers (open/closed principle).
abstract interface class LayoutGenerator {
  String get id;
  String get label;
  String get description;
  List<GeneratorParam> get parameters;

  /// Produces a brand-new set of elements for [base]. The returned schema
  /// keeps [base]'s id/name/domainType but typically replaces canvas size
  /// and always replaces the element list.
  LayoutSchema generate(LayoutSchema base, Map<String, num> params);
}

/// Small shared helper so every generator produces readable, collision-free
/// element ids (e.g. `rack-001`, `bay-001`, `bay-002`, ...) without each
/// generator re-implementing counter bookkeeping.
class IdSequence {
  final Map<String, int> _counters = {};

  String next(String prefix) {
    final n = (_counters[prefix] ?? 0) + 1;
    _counters[prefix] = n;
    return '$prefix-${n.toString().padLeft(3, '0')}';
  }
}

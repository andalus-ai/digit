import 'dart:convert';

import '../geometry/digit_rect.dart';
import 'legacy_digit_document.dart';

/// A non-fatal issue found while reading legacy layout fields.
final class LegacyLayoutDiagnostic {
  const LegacyLayoutDiagnostic({
    required this.code,
    required this.path,
    required this.message,
  });

  final String code;
  final String path;
  final String message;

  @override
  String toString() => '$code at $path: $message';
}

/// A read-only semantic projection of a legacy layout document.
///
/// The original [LegacyLayoutDocument] remains the persistence source of
/// truth. This view never writes defaults back or changes the raw payload.
final class LegacyLayoutView {
  LegacyLayoutView._({
    required this.document,
    required this.id,
    required this.name,
    required this.components,
    required this.diagnostics,
  });

  factory LegacyLayoutView.fromDocument(LegacyLayoutDocument document) {
    final raw = document.layoutData;
    final diagnostics = <LegacyLayoutDiagnostic>[];
    final rawComponents = raw['components'];
    final components = <LegacyComponentView>[];

    if (rawComponents == null) {
      diagnostics.add(const LegacyLayoutDiagnostic(
        code: 'missing_components',
        path: r'$.components',
        message: 'The components field is absent; no components were read.',
      ));
    } else if (rawComponents is! List) {
      diagnostics.add(const LegacyLayoutDiagnostic(
        code: 'invalid_components',
        path: r'$.components',
        message: 'The components field is not an array.',
      ));
    } else {
      for (var index = 0; index < rawComponents.length; index++) {
        final value = rawComponents[index];
        if (value is! Map) {
          diagnostics.add(LegacyLayoutDiagnostic(
            code: 'invalid_component',
            path: r'$.components[' '$index]',
            message: 'The component entry is not an object.',
          ));
          continue;
        }
        final component = LegacyComponentView._(
          _copyMap(value),
          r'$.components[' '$index]',
        );
        components.add(component);
        diagnostics.addAll(component.diagnostics);
      }
    }

    return LegacyLayoutView._(
      document: document,
      id: raw['id'] is String ? raw['id'] as String : null,
      name: raw['name'] is String ? raw['name'] as String : null,
      components: List.unmodifiable(components),
      diagnostics: List.unmodifiable(diagnostics),
    );
  }

  /// Original lossless document; use its codec when re-encoding.
  final LegacyLayoutDocument document;
  final String? id;
  final String? name;
  final List<LegacyComponentView> components;
  final List<LegacyLayoutDiagnostic> diagnostics;

  bool get hasDiagnostics => diagnostics.isNotEmpty;
}

/// Read-only common fields from one legacy component object.
final class LegacyComponentView {
  LegacyComponentView._(this._raw, this.path) {
    final issues = <LegacyLayoutDiagnostic>[];
    final x = _number('x', issues);
    final y = _number('y', issues);
    final width = _number('width', issues);
    final height = _number('height', issues);

    if (width != null && width < 0) {
      issues.add(_issue(
        'invalid_geometry',
        'width',
        'Width must be non-negative; raw value is preserved.',
      ));
    }
    if (height != null && height < 0) {
      issues.add(_issue(
        'invalid_geometry',
        'height',
        'Height must be non-negative; raw value is preserved.',
      ));
    }

    _geometry = x != null &&
            y != null &&
            width != null &&
            height != null &&
            width >= 0 &&
            height >= 0
        ? LayoutRect(
            left: x,
            top: y,
            width: width,
            height: height,
          )
        : null;
    diagnostics = List.unmodifiable(issues);
  }

  final Map<String, Object?> _raw;
  final String path;
  late final LayoutRect? _geometry;
  late final List<LegacyLayoutDiagnostic> diagnostics;

  String? get id => _raw['id'] is String ? _raw['id'] as String : null;

  /// Known or extension-defined component key, without enum coercion.
  String? get kindKey =>
      _raw['type'] is String ? _raw['type'] as String : null;

  /// The unmodified type value, including malformed or future values.
  Object? get rawKindValue => _raw['type'];

  LayoutRect? get geometry => _geometry;

  bool? get isLocked =>
      _raw['isLocked'] is bool ? _raw['isLocked'] as bool : null;

  bool? get isVisible =>
      _raw['isVisible'] is bool ? _raw['isVisible'] as bool : null;

  /// Returns a deep copy; callers cannot mutate the view's snapshot.
  Map<String, Object?> get rawData => _copyMap(_raw);

  double? _number(String field, List<LegacyLayoutDiagnostic> issues) {
    final value = _raw[field];
    if (value == null) {
      issues.add(_issue(
        'missing_geometry_field',
        field,
        'No default was applied; geometry remains unavailable.',
      ));
      return null;
    }
    if (value is! num || !value.isFinite) {
      issues.add(_issue(
        'invalid_geometry_field',
        field,
        'Expected a finite number; raw value is preserved.',
      ));
      return null;
    }
    return value.toDouble();
  }

  LegacyLayoutDiagnostic _issue(
    String code,
    String field,
    String message,
  ) =>
      LegacyLayoutDiagnostic(
        code: code,
        path: '$path.$field',
        message: message,
      );
}

Map<String, Object?> _copyMap(Map source) =>
    (jsonDecode(jsonEncode(source)) as Map).cast<String, Object?>();

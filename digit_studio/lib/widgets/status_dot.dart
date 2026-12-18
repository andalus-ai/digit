import 'package:flutter/material.dart';

/// A small colored circle, typically paired with a text label to indicate
/// status/category. Domain-agnostic (not tied to `ElementStatus`).
class StatusDot extends StatelessWidget {
  final Color color;
  final double size;

  const StatusDot({super.key, required this.color, this.size = 10});

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

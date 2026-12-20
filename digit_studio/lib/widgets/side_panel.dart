import 'package:flutter/material.dart';

/// A fixed-width, scrollable side panel container with the app's standard
/// panel background. Domain-agnostic — used by the palette, inspector and
/// operations panel so their visual chrome (width, background, scroll
/// behavior, padding) stays in exactly one place.
class SidePanel extends StatelessWidget {
  final double width;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  const SidePanel({
    super.key,
    this.width = 280,
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: ListView(padding: padding, children: children),
    );
  }
}

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:alhambra_layout_editor_core/layout_editor_core.dart';
import 'package:flutter/material.dart';

import 'layout_component_registry.dart';

/// Shared 2D canvas presentation for POS, Dashboard and Restaurant extensions.
///
/// The host supplies a domain-neutral document and an instance-scoped renderer
/// registry. The widget owns only local selection and gesture history; durable
/// persistence, publishing and domain validation remain with the host.
class LayoutEditorCanvas extends StatefulWidget {
  const LayoutEditorCanvas({
    super.key,
    required this.document,
    required this.registry,
    required this.onDocumentChanged,
    this.canvasWidth = 1600,
    this.canvasHeight = 1000,
    this.gridSize = 10,
    this.showGrid = true,
    this.backgroundColor = const Color(0xFFF7F8FA),
    this.snapSettings,
  });

  final LayoutDocument document;
  final LayoutComponentRegistry registry;
  final ValueChanged<LayoutDocument> onDocumentChanged;
  final double canvasWidth;
  final double canvasHeight;
  final double gridSize;
  final bool showGrid;
  final Color backgroundColor;
  final LayoutSnapSettings? snapSettings;

  @override
  State<LayoutEditorCanvas> createState() => _LayoutEditorCanvasState();
}

class _LayoutEditorCanvasState extends State<LayoutEditorCanvas> {
  late LayoutDocument _document;
  late LayoutDocumentHistory _history;
  EditorSelection _selection = EditorSelection.empty();
  LayoutGesture? _activeGesture;
  double _dragDeltaX = 0;
  double _dragDeltaY = 0;

  @override
  void initState() {
    super.initState();
    _document = widget.document;
    _history = LayoutDocumentHistory(_document);
  }

  @override
  void didUpdateWidget(covariant LayoutEditorCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.document, widget.document) &&
        widget.document != _document) {
      _document = widget.document;
      _history = LayoutDocumentHistory(_document);
      _selection = EditorSelection(
        _selection.nodeIds.where(
          (id) => _document.nodeById(id) != null,
        ),
      );
      _activeGesture = null;
    }
  }

  void _select(String nodeId, {required bool additive}) {
    setState(() {
      _selection = additive
          ? _selection.toggle(nodeId)
          : _selection.selectOnly(nodeId);
    });
  }

  void _startMove(String nodeId) {
    if (!_selection.contains(nodeId)) {
      _selection = _selection.selectOnly(nodeId);
    }
    _dragDeltaX = 0;
    _dragDeltaY = 0;
    _activeGesture = LayoutGesture.move(
      document: _document,
      selection: _selection,
      snapSettings: widget.snapSettings ??
          LayoutSnapSettings(gridSize: widget.gridSize),
    );
  }

  void _updateMove(DragUpdateDetails details) {
    final gesture = _activeGesture;
    if (gesture == null) return;
    _dragDeltaX += details.delta.dx;
    _dragDeltaY += details.delta.dy;
    final moved = gesture.updateMove(_dragDeltaX, _dragDeltaY);
    setState(() => _document = moved);
  }

  void _finishMove() {
    final gesture = _activeGesture;
    if (gesture == null) return;
    final draft = gesture.finish();
    _activeGesture = null;
    if (draft != _history.current) {
      _document = _history.commit(draft);
      widget.onDocumentChanged(_document);
    }
    setState(() {});
  }

  void _cancelMove() {
    final gesture = _activeGesture;
    if (gesture == null) return;
    _document = gesture.cancel();
    _activeGesture = null;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.backgroundColor,
      child: ClipRect(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            child: SizedBox(
              width: widget.canvasWidth,
              height: widget.canvasHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (widget.showGrid)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _LayoutGridPainter(
                          gridSize: widget.gridSize,
                        ),
                      ),
                    ),
                  for (final node in _document.nodes)
                    _buildNode(node),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNode(LayoutNode node) {
    final definition = widget.registry[node.kind];
    final selected = _selection.contains(node.id);
    final child = definition?.builder(context, node, selected) ??
        _UnknownLayoutNode(node: node);
    return Positioned(
      key: ValueKey(node.id),
      left: node.geometry.left,
      top: node.geometry.top,
      width: node.geometry.width,
      height: node.geometry.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(node.id, additive: false),
        onLongPress: () => _select(node.id, additive: true),
        onPanStart: (_) {
          _select(node.id, additive: false);
          _startMove(node.id);
        },
        onPanUpdate: _updateMove,
        onPanEnd: (_) => _finishMove(),
        onPanCancel: _cancelMove,
        child: DecoratedBox(
          decoration: selected
              ? BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                )
              : const BoxDecoration(),
          child: child,
        ),
      ),
    );
  }
}

class _UnknownLayoutNode extends StatelessWidget {
  const _UnknownLayoutNode({required this.node});

  final LayoutNode node;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            node.kind,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ),
    );
  }
}

class _LayoutGridPainter extends CustomPainter {
  const _LayoutGridPainter({required this.gridSize});

  final double gridSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (!gridSize.isFinite || gridSize <= 0) return;
    final paint = Paint()
      ..color = const Color(0x18000000)
      ..strokeWidth = 0.5;
    for (var x = 0.0; x <= size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutGridPainter oldDelegate) =>
      oldDelegate.gridSize != gridSize;
}

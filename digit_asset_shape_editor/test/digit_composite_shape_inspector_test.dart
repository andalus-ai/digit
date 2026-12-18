import 'package:alhambra_digit_core/digit_core.dart' show LayoutMetadataAssetReference;
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('composite inspector selects and duplicates exact-version parts',
      (tester) async {
    final definition = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'set', version: 1),
      displayName: 'Set',
      parts: const [
        LayoutShapePart(
          partId: 'part-a',
          shape: LayoutMetadataAssetReference(assetId: 'chair', version: 3),
          left: 0.1, top: 0.1, width: 0.2, height: 0.2,
        ),
        LayoutShapePart(
          partId: 'part-b',
          shape: LayoutMetadataAssetReference(assetId: 'chair', version: 3),
          left: 0.5, top: 0.5, width: 0.2, height: 0.2,
        ),
      ],
    );
    final catalog = LayoutShapeCatalogSnapshot(shapes: [
      LayoutPathShapeAsset(LayoutShapeDefinition(
        reference: const LayoutMetadataAssetReference(assetId: 'chair', version: 3),
        displayName: 'Chair',
        commands: const [
          LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
          LayoutPathCommand(operation: LayoutPathOperation.close),
        ],
      )),
    ]);
    LayoutCompositeShapeDefinition? changed;
    LayoutCompositeShapeDefinition? committed;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SizedBox(
        width: 420,
        height: 800,
        child: LayoutCompositeShapeInspector(
          definition: definition,
          catalog: catalog,
          onChanged: (value) => changed = value,
          onChangeEnd: (value) => committed = value,
          createPartId: () => 'part-chair-copy',
        ),
      ),
    )));
    expect(find.text('Composite parts'), findsOneWidget);
    expect(find.text('chair · v3'), findsOneWidget);
    await tester.tap(find.text('Duplicate'));
    await tester.pump();
    expect(changed?.parts, hasLength(3));
    expect(committed?.parts.last.shape.version, 3);
    expect(committed?.parts.last.partId, 'part-chair-copy');
  });

  testWidgets('inspector selection follows stable part ID after reorder',
      (tester) async {
    final original = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'stable-set', version: 1),
      displayName: 'Stable set',
      parts: const [
        LayoutShapePart(
          partId: 'part-a',
          shape: LayoutMetadataAssetReference(assetId: 'chair', version: 3),
          left: 0.1, top: 0.1, width: 0.2, height: 0.2,
        ),
        LayoutShapePart(
          partId: 'part-b',
          shape: LayoutMetadataAssetReference(assetId: 'chair', version: 3),
          left: 0.5, top: 0.5, width: 0.2, height: 0.2,
        ),
      ],
    );
    final reordered = LayoutCompositeShapeEditing.reorderPart(
      original, fromIndex: 1, toIndex: 0,
    );
    final catalog = LayoutShapeCatalogSnapshot(shapes: [
      LayoutPathShapeAsset(LayoutShapeDefinition(
        reference: const LayoutMetadataAssetReference(assetId: 'chair', version: 3),
        displayName: 'Chair',
        commands: const [
          LayoutPathCommand(operation: LayoutPathOperation.moveTo, x1: 0, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 0),
          LayoutPathCommand(operation: LayoutPathOperation.lineTo, x1: 1, y1: 1),
          LayoutPathCommand(operation: LayoutPathOperation.close),
        ],
      )),
    ]);
    Widget buildEditor(LayoutCompositeShapeDefinition definition) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 420,
          height: 800,
          child: LayoutCompositeShapeInspector(
            definition: definition,
            catalog: catalog,
            selectedPartId: 'part-b',
            onChanged: (_) {},
            onChangeEnd: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(buildEditor(original));
    expect(tester.widget<ListTile>(
      find.byKey(const ValueKey('composite-part-part-b')),
    ).selected, isTrue);
    await tester.pumpWidget(buildEditor(reordered));
    expect(tester.widget<ListTile>(
      find.byKey(const ValueKey('composite-part-part-b')),
    ).selected, isTrue);
    expect(find.text('Selected part 1'), findsOneWidget);
  });

}

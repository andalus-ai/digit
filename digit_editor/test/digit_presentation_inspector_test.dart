import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('image inspector emits validated immutable patches',
      (tester) async {
    const initial = LayoutImagePlacement(
      asset: LayoutAssetVersionRef(assetId: 'menu-photo', version: 2),
    );
    LayoutImagePlacement? changed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LayoutImageInspector(
            value: initial,
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    ));

    await tester.ensureVisible(find.text('Flip horizontally'));
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pump();

    expect(changed, isNotNull);
    expect(changed!.flipHorizontal, isTrue);
    expect(changed!.asset, initial.asset);
    expect(changed!.validated(), same(changed));
  });

  testWidgets('background inspector changes kind and pattern metadata',
      (tester) async {
    final initial = LayoutCanvasBackground(
      kind: LayoutBackgroundKind.solid,
      colorArgb: 0xFFFFFFFF,
    );
    LayoutCanvasBackground? changed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LayoutCanvasBackgroundInspector(
            value: initial,
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    ));

    await tester.tap(find.byType(DropdownButtonFormField<LayoutBackgroundKind>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pattern').last);
    await tester.pumpAndSettle();

    expect(changed?.kind, LayoutBackgroundKind.pattern);
    expect(changed!.validated(), same(changed));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LayoutCanvasBackgroundInspector(
            value: changed!,
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    ));
    expect(find.text('Pattern spacing'), findsOneWidget);
    expect(find.text('Pattern color (ARGB hex)'), findsOneWidget);
  });

  testWidgets('disabled inspector does not expose active controls',
      (tester) async {
    const value = LayoutImagePlacement(
      asset: LayoutAssetVersionRef(assetId: 'disabled-image', version: 1),
    );
    var called = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutImageInspector(
          value: value,
          enabled: false,
          onChanged: (_) => called = true,
        ),
      ),
    ));

    final flip = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Flip horizontally'),
    );
    expect(flip.onChanged, isNull);
    expect(called, isFalse);
  });
}

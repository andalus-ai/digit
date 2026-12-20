import 'package:alhambra_digit_editor/digit_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('layout rotation math', () {
    test('normalizes negative and full-turn angles', () {
      expect(normalizeLayoutRotation(-90), 270);
      expect(normalizeLayoutRotation(720), 0);
    });

    test('uses shortest signed delta across zero degrees', () {
      expect(signedLayoutRotationDelta(350, 10), 20);
      expect(signedLayoutRotationDelta(10, 350), -20);
    });

    test('snaps only inside configured threshold', () {
      const settings = LayoutRotationSnapSettings(
        incrementDegrees: 15,
        thresholdDegrees: 2,
      );
      expect(settings.apply(29), 30);
      expect(settings.apply(26), 26);
    });

    test('calculates pointer rotation around supplied center', () {
      final angle = layoutRotationFromPointer(
        center: Offset.zero,
        startPointer: const Offset(10, 0),
        currentPointer: const Offset(0, 10),
        startDegrees: 20,
        snapSettings: const LayoutRotationSnapSettings(enabled: false),
      );
      expect(angle, closeTo(110, 0.0001));
    });

    test('rejects invalid snap settings and non-finite angles', () {
      expect(
        () => const LayoutRotationSnapSettings(
          incrementDegrees: 0,
        ).validated(),
        throwsArgumentError,
      );
      expect(() => normalizeLayoutRotation(double.nan), throwsArgumentError);
    });
  });

  testWidgets('previews while dragging and commits once on pointer up',
      (tester) async {
    final previews = <double>[];
    final commits = <double>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LayoutRotationHandle(
            centerGlobal: const Offset(150, 150),
            valueDegrees: 0,
            snapSettings: const LayoutRotationSnapSettings(
              enabled: false,
            ),
            onPreviewChanged: previews.add,
            onCommitted: commits.add,
          ),
        ),
      ),
    ));

    final handle = tester.getCenter(find.byType(LayoutRotationHandle));
    final gesture = await tester.startGesture(handle);
    await gesture.moveTo(const Offset(200, 150));
    await tester.pump();
    await gesture.moveTo(const Offset(150, 200));
    await tester.pump();
    expect(previews, isNotEmpty);
    expect(commits, isEmpty);
    await gesture.up();
    await tester.pump();

    expect(commits, hasLength(1));
    expect(commits.single, closeTo(90, 0.001));
  });

  testWidgets('semantic increase commits an accessible angle adjustment',
      (tester) async {
    final commits = <double>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LayoutRotationHandle(
          centerGlobal: const Offset(100, 100),
          valueDegrees: 15,
          onPreviewChanged: (_) {},
          onCommitted: commits.add,
        ),
      ),
    ));

    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    expect(
      find.bySemanticsLabel('Rotate selection'),
      findsOneWidget,
    );
    final node = tester.getSemantics(find.byType(LayoutRotationHandle));
    tester.binding.pipelineOwner.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.increase,
    );
    await tester.pump();
    expect(commits, [16]);
  });
}

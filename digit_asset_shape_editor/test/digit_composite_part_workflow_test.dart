import 'package:alhambra_digit_core/digit_core.dart' show LayoutMetadataAssetReference;
import 'package:alhambra_digit_shape/digit_asset_shape.dart';
import 'package:alhambra_digit_asset_shape_editor/digit_asset_shape_editor.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutCompositeShapeDefinition fixture() => LayoutCompositeShapeDefinition(
  reference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 4),
  displayName: 'Table set',
  parts: const [
    LayoutShapePart(partId: 'part-chair-a',
      shape: LayoutMetadataAssetReference(assetId: 'chair', version: 2),
      left: 0.1, top: 0.1, width: 0.2, height: 0.2),
    LayoutShapePart(partId: 'part-chair-b',
      shape: LayoutMetadataAssetReference(assetId: 'chair', version: 2),
      left: 0.4, top: 0.2, width: 0.2, height: 0.2),
    LayoutShapePart(partId: 'part-table',
      shape: LayoutMetadataAssetReference(assetId: 'table', version: 7),
      left: 0.7, top: 0.3, width: 0.2, height: 0.2),
  ],
);

void main() {
  test('selection toggles and is bound to its exact definition revision', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.single(source, 0)
        .toggle(source, 2);
    expect(selection.indices, {0, 2});
    expect(selection.partIds, {'part-chair-a', 'part-table'});
    expect(() => selection.validate(fixture()), returnsNormally);
    expect(selection.selectAll(source).length, 3);
  });

  test('copies and pastes selected parts with exact pinned references', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.empty(source)
        .toggle(source, 0).toggle(source, 2);
    final clipboard = LayoutCompositePartWorkflow.copy(source, selection);
    final pasted = LayoutCompositePartWorkflow.paste(source, clipboard, newPartIds: ['pasted-chair', 'pasted-table']);
    expect(pasted.parts, hasLength(5));
    expect(pasted.parts[3].partId, 'pasted-chair');
    expect(pasted.parts[3].shape.assetId, 'chair');
    expect(pasted.parts[3].shape.version, 2);
    expect(pasted.parts[4].partId, 'pasted-table');
    expect(pasted.parts[4].shape.assetId, 'table');
    expect(pasted.parts[4].shape.version, 7);
    expect(source.parts, hasLength(3));
  });

  test('moves and rotates all selected parts immutably', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.empty(source)
        .toggle(source, 0).toggle(source, 1);
    final moved = LayoutCompositePartWorkflow.moveSelected(
      source, selection, dx: 0.01, dy: 0.02,
    );
    expect(moved.parts[0].left, closeTo(0.11, 1e-10));
    expect(moved.parts[1].top, closeTo(0.22, 1e-10));
    final reordered = LayoutCompositeShapeEditing.reorderPart(
      moved, fromIndex: 0, toIndex: 2,
    );
    expect(() => selection.validate(reordered), returnsNormally);
    final movedSelection = LayoutCompositePartSelection.empty(moved)
        .toggle(moved, 0).toggle(moved, 1);
    final rotated = LayoutCompositePartWorkflow.rotateSelected(
      moved, movedSelection, deltaDegrees: 15,
    );
    expect(rotated.parts[0].rotationDegrees, 15);
    expect(rotated.parts[1].rotationDegrees, 15);
    expect(source.parts[0].rotationDegrees, 0);
  });

  test('deletes selection but retains at least one part', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.empty(source)
        .toggle(source, 0).toggle(source, 1);
    final remaining = LayoutCompositePartWorkflow.deleteSelected(source, selection);
    expect(remaining.parts, hasLength(1));
    expect(selection.clear(remaining).isEmpty, isTrue);
    final all = selection.toggle(source, 2);
    expect(() => LayoutCompositePartWorkflow.deleteSelected(source, all),
        throwsStateError);
  });



  test('selection is scoped to composite asset version and can be cleared', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.single(source, 0);
    final nextVersion = LayoutCompositeShapeDefinition(
      reference: const LayoutMetadataAssetReference(assetId: 'table-set', version: 5),
      displayName: source.displayName,
      parts: source.parts,
    );
    expect(() => selection.validate(nextVersion), throwsStateError);
    expect(selection.clear(nextVersion).isEmpty, isTrue);
  });

  test('selection follows stable IDs through reorder and subsequent edits', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.single(source, 0);
    final reordered = LayoutCompositeShapeEditing.reorderPart(
      source, fromIndex: 0, toIndex: 2,
    );
    expect(() => selection.validate(reordered), returnsNormally);
    final moved = LayoutCompositePartWorkflow.moveSelected(
      reordered, selection, dx: 0.01, dy: 0,
    );
    final selected = moved.parts.singleWhere((part) => part.partId == 'part-chair-a');
    expect(selected.left, closeTo(0.11, 1e-10));
    expect(moved.parts[2].partId, 'part-chair-a');
  });

  test('duplicate and align operations preserve unique stable identities', () {
    final source = fixture();
    final duplicated = LayoutCompositeShapeEditing.duplicatePart(
      source, partIndex: 0, newPartId: 'part-chair-copy',
    );
    final ids = duplicated.parts.map((part) => part.partId).toSet();
    expect(ids, hasLength(duplicated.parts.length));
    expect(duplicated.parts[0].partId, 'part-chair-a');
    expect(duplicated.parts.last.partId, isNot('part-chair-a'));
    final aligned = LayoutCompositeShapeEditing.alignTop(duplicated);
    expect(aligned.parts.map((part) => part.partId).toSet(), ids);
  });


  test('duplicate and paste reject reused or incomplete host IDs', () {
    final source = fixture();
    expect(
      () => LayoutCompositeShapeEditing.duplicatePart(
        source, partIndex: 0, newPartId: 'part-chair-a',
      ),
      throwsArgumentError,
    );
    final selection = LayoutCompositePartSelection.single(source, 0);
    final clipboard = LayoutCompositePartWorkflow.copy(source, selection);
    expect(
      () => LayoutCompositePartWorkflow.paste(
        source, clipboard, newPartIds: const [],
      ),
      throwsArgumentError,
    );
    expect(
      () => LayoutCompositePartWorkflow.paste(
        source, clipboard, newPartIds: const ['part-chair-a'],
      ),
      throwsArgumentError,
    );
  });

  test('keyboard commands support fine nudges and rotation', () {
    final source = fixture();
    final selection = LayoutCompositePartSelection.single(source, 1);
    final nudged = LayoutCompositePartKeyboard.apply(
      source, selection, LayoutCompositePartKeyCommand.nudgeRight, fine: true,
    );
    expect(nudged.parts[1].left, closeTo(0.401, 1e-10));
    final rotated = LayoutCompositePartKeyboard.apply(
      source, selection, LayoutCompositePartKeyCommand.rotateClockwise,
    );
    expect(rotated.parts[1].rotationDegrees, 1);
  });
}



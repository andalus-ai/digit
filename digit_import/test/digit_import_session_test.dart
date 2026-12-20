import 'package:alhambra_digit_archive/digit_archive.dart';
import 'package:alhambra_digit_core/digit_core.dart';
import 'package:alhambra_digit_import/digit_import.dart';
import 'package:test/test.dart';

class FakeHost implements LayoutImportHost {
  FakeHost({this.conflicts = const [], LayoutImportValidation? validation})
      : validation = validation ?? LayoutImportValidation(errors: []);
  final List<LayoutImportConflict> conflicts;
  LayoutImportValidation validation;
  int stageCalls = 0;
  int validateCalls = 0;
  int activateCalls = 0;
  int rollbackCalls = 0;

  @override
  Future<LayoutImportStagedData> stage({required String sessionId, required LayoutArchiveImportPreview preview}) async {
    stageCalls++;
    return LayoutImportStagedData(stageToken: 'opaque-stage-token', conflicts: conflicts);
  }
  @override
  Future<LayoutImportValidation> validate({required String sessionId, required String stageToken, required List<LayoutImportConflictResolution> resolutions}) async {
    validateCalls++;
    return validation;
  }
  @override
  Future<LayoutImportCommitReceipt> activate({required String sessionId, required String stageToken, required List<LayoutImportConflictResolution> resolutions}) async {
    activateCalls++;
    return LayoutImportCommitReceipt(activationId: 'activation-1', activatedAt: DateTime.utc(2026));
  }
  @override
  Future<void> rollback({required String sessionId, required String stageToken}) async { rollbackCalls++; }
}

LayoutArchiveImportPreview preview() {
  final document = LayoutDocument(id: 'layout-1', nodes: [
    LayoutNode(id: 'node-1', kind: 'sample.card', geometry: LayoutRect(left: 0, top: 0, width: 10, height: 10)),
  ]);
  final manifest = LayoutAssetManifest(layoutId: 'layout-1', assets: [
    LayoutAssetReference(id: 'asset-1', kind: 'image', mimeType: 'image/png', fileName: 'sample.png', byteLength: 1),
  ]);
  final package = LayoutPortablePackage(document: document, assetManifest: manifest, assetBytes: {'asset-1': [1]}, assetUsages: [
    LayoutAssetUsage(assetId: 'asset-1', nodeId: 'node-1'),
  ]);
  return LayoutArchiveImportPreview(package: package, archiveByteLength: 20, expandedByteLength: 10, assetCount: 1);
}

void main() {
  test('stages, validates and atomically activates after explicit resolution', () async {
    final host = FakeHost(conflicts: const [
      LayoutImportConflict(id: 'c1', importedAssetId: 'asset-1', existingAssetId: 'asset-old', reason: 'same stable ID'),
    ]);
    final session = LayoutImportSession(sessionId: 'session-1', preview: preview(), host: host);
    await session.stage();
    expect(session.state, LayoutImportState.staged);
    await expectLater(session.validate(), throwsStateError);
    session.resolve(const LayoutImportConflictResolution(conflictId: 'c1', policy: LayoutImportConflictPolicy.keepExisting));
    expect((await session.validate()).isValid, isTrue);
    final receipt = await session.commit();
    expect(receipt.activationId, 'activation-1');
    expect(session.state, LayoutImportState.committed);
    expect(host.stageCalls, 1);
    expect(host.validateCalls, 1);
    expect(host.activateCalls, 1);
    expect(host.rollbackCalls, 0);
  });

  test('supports keepBoth only with a distinct target ID', () async {
    final host = FakeHost(conflicts: const [
      LayoutImportConflict(id: 'c1', importedAssetId: 'asset-1', existingAssetId: 'asset-old', reason: 'collision'),
    ]);
    final session = LayoutImportSession(sessionId: 'session-2', preview: preview(), host: host);
    await session.stage();
    expect(() => session.resolve(const LayoutImportConflictResolution(
      conflictId: 'c1', policy: LayoutImportConflictPolicy.keepBoth, newAssetId: 'asset-1',
    )), throwsArgumentError);
    session.resolve(const LayoutImportConflictResolution(
      conflictId: 'c1', policy: LayoutImportConflictPolicy.keepBoth, newAssetId: 'asset-new',
    ));
    expect(session.resolutions.single.newAssetId, 'asset-new');
  });

  test('failed validation blocks activation but permits correction and revalidation', () async {
    final host = FakeHost(validation: LayoutImportValidation(errors: ['domain constraint']));
    final session = LayoutImportSession(sessionId: 'session-3', preview: preview(), host: host);
    await session.stage();
    expect((await session.validate()).isValid, isFalse);
    expect(session.state, LayoutImportState.resolved);
    await expectLater(session.commit(), throwsStateError);
    host.validation = LayoutImportValidation(errors: [], warnings: ['review recommended']);
    expect((await session.validate()).warnings, ['review recommended']);
    await session.commit();
    expect(session.state, LayoutImportState.committed);
  });

  test('cancel rolls back staged data and prevents later activation', () async {
    final host = FakeHost();
    final session = LayoutImportSession(sessionId: 'session-4', preview: preview(), host: host);
    await session.stage();
    await session.cancel();
    expect(session.state, LayoutImportState.cancelled);
    expect(host.rollbackCalls, 1);
    expect(() => session.commit(), throwsStateError);
  });

  test('rejects unknown conflict IDs and operations after commit', () async {
    final host = FakeHost(conflicts: const [
      LayoutImportConflict(id: 'c1', importedAssetId: 'asset-1', existingAssetId: 'asset-old', reason: 'collision'),
    ]);
    final session = LayoutImportSession(sessionId: 'session-5', preview: preview(), host: host);
    await session.stage();
    expect(() => session.resolve(const LayoutImportConflictResolution(
      conflictId: 'missing', policy: LayoutImportConflictPolicy.keepExisting,
    )), throwsArgumentError);
    session.resolve(const LayoutImportConflictResolution(conflictId: 'c1', policy: LayoutImportConflictPolicy.replaceExisting));
    await session.validate();
    await session.commit();
    await expectLater(session.cancel(), throwsStateError);
  });
}

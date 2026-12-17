import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/evidence_ledger.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('ledger_'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<List<Evidence>> chain(int n) async {
    final out = <Evidence>[];
    var prev = genesisHash;
    for (var i = 1; i <= n; i++) {
      final f = File('${dir.path}/$i.jpg')..writeAsBytesSync([i, i + 1, i + 2]);
      final fields = LedgerFields(
        lossId: 1,
        seq: i,
        step: 'bite_marks',
        sha256: await sha256OfFile(f),
        sizeBytes: 3,
        capturedAt: DateTime.utc(2026, 10, 12, 8, i),
        latitude: 43.0871,
        longitude: -109.8843,
        accuracyM: 4.2,
        source: 'camera',
        prevHash: prev,
      );
      final e = Evidence(
        id: i,
        lossId: 1,
        seq: i,
        step: fields.step,
        filePath: '$i.jpg',
        sha256: fields.sha256,
        sizeBytes: 3,
        capturedAt: fields.capturedAt,
        latitude: fields.latitude,
        longitude: fields.longitude,
        accuracyM: fields.accuracyM,
        source: EvidenceSource.camera,
        prevHash: prev,
        entryHash: fields.entryHash(),
      );
      prev = e.entryHash;
      out.add(e);
    }
    return out;
  }

  Future<File?> reader(Evidence e) async => File('${dir.path}/${e.filePath}');

  test('the canonical record is stable', () {
    final f = LedgerFields(
      lossId: 3,
      seq: 2,
      step: 'tracks',
      sha256: 'ab' * 32,
      sizeBytes: 1024,
      capturedAt: DateTime.utc(2026, 10, 12, 8, 15, 30),
      latitude: 43.08712345,
      longitude: -109.8843,
      accuracyM: 4.25,
      source: 'camera',
      prevHash: genesisHash,
    );
    expect(
      f.canonical(),
      'gameloss-evidence-v1|3|2|tracks|${'ab' * 32}|1024|'
      '2026-10-12T08:15:30.000Z|43.087123|-109.884300|4.3|camera|$genesisHash',
    );
    expect(f.entryHash(), hasLength(64));
  });

  test('an untouched chain verifies', () async {
    final entries = await chain(3);
    final check = await verifyLedger(entries, reader);
    expect(check.ok, isTrue, reason: check.problems.join('\n'));
    expect(check.checked, 3);
    expect(ledgerHead(entries), entries.last.entryHash);
  });

  test('detects an altered photo', () async {
    final entries = await chain(3);
    File('${dir.path}/2.jpg').writeAsBytesSync([9, 9, 9]);
    final check = await verifyLedger(entries, reader);
    expect(check.problems.single, contains('Entry 2: the photo was altered'));
  });

  test('detects a changed time stamp or position', () async {
    final entries = await chain(3);
    final e = entries[1];
    entries[1] = Evidence(
      id: e.id,
      lossId: e.lossId,
      seq: e.seq,
      step: e.step,
      filePath: e.filePath,
      sha256: e.sha256,
      sizeBytes: e.sizeBytes,
      capturedAt: e.capturedAt.subtract(const Duration(days: 2)),
      latitude: e.latitude,
      longitude: e.longitude,
      accuracyM: e.accuracyM,
      source: e.source,
      prevHash: e.prevHash,
      entryHash: e.entryHash,
    );
    final check = await verifyLedger(entries, reader);
    expect(check.problems.single, contains('Entry 2'));
  });

  test('detects a removed entry and a missing file', () async {
    final entries = await chain(4)
      ..removeAt(1);
    File('${dir.path}/4.jpg').deleteSync();
    final check = await verifyLedger(entries, reader);
    expect(check.ok, isFalse);
    expect(
      check.problems.any((p) => p.contains('an entry is missing')),
      isTrue,
    );
    expect(check.problems.any((p) => p.contains('does not link')), isTrue);
    expect(check.problems.any((p) => p.contains('file is missing')), isTrue);
  });
}

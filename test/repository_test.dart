import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/data/repository.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/evidence_ledger.dart';
import 'package:gameloss/src/services/evidence_service.dart';
import 'package:gameloss/src/services/location_service.dart';
import 'package:gameloss/src/services/storage.dart';

import 'support/fixtures.dart';

void main() {
  late GamelossRepository repo;

  setUp(() async => repo = await openTestRepository());
  tearDown(() => repo.close());

  Loss newLoss() => Loss(
    title: 'Calf killed',
    kind: LossKind.livestock,
    cause: Cause.wolf,
    stateCode: 'WY',
    programId: 'wy-wgfd-game-damage',
    discoveredAt: DateTime(2026, 10, 12, 7, 40),
    livestockClass: LivestockClass.calf,
    headDead: 2,
    createdAt: DateTime(2026, 10, 12, 8),
  );

  test('profile round-trips and starts empty', () async {
    expect((await repo.profile()).isEmpty, isTrue);
    await repo.saveProfile(
      const RanchProfile(ownerName: 'Dana', brand: 'Bar W', defaultState: 'WY'),
    );
    final p = await repo.profile();
    expect(p.ownerName, 'Dana');
    expect(p.brand, 'Bar W');
    expect(p.remindersEnabled, isTrue);
  });

  test('losses keep their local times and enums', () async {
    final id = await repo.saveLoss(newLoss());
    final l = (await repo.loss(id))!;
    expect(l.discoveredAt, DateTime(2026, 10, 12, 7, 40));
    expect(l.cause, Cause.wolf);
    expect(l.livestockClass, LivestockClass.calf);
    expect(l.headDead, 2);
    await repo.saveLoss(l.copyWith(finding: Finding.confirmed));
    expect((await repo.loss(id))!.finding, Finding.confirmed);
  });

  test('every write bumps the change signal', () async {
    var hits = 0;
    repo.changes.addListener(() => hits++);
    final id = await repo.saveLoss(newLoss());
    await repo.saveEvent(
      LossEvent(
        lossId: id,
        type: EventType.report,
        occurredAt: DateTime(2026, 10, 12),
      ),
    );
    expect(hits, 2);
  });

  test('evidence entries chain and get sequence numbers', () async {
    final id = await repo.saveLoss(newLoss());
    final a = await repo.appendEvidence(
      lossId: id,
      step: 'scene',
      filePath: '$id/a.jpg',
      sha256: 'a' * 64,
      sizeBytes: 10,
      capturedAt: DateTime.utc(2026, 10, 12, 8),
      source: 'camera',
    );
    final b = await repo.appendEvidence(
      lossId: id,
      step: 'carcass',
      filePath: '$id/b.jpg',
      sha256: 'b' * 64,
      sizeBytes: 10,
      capturedAt: DateTime.utc(2026, 10, 12, 8, 1),
      source: 'camera',
    );
    expect(a.seq, 1);
    expect(a.prevHash, genesisHash);
    expect(b.seq, 2);
    expect(b.prevHash, a.entryHash);
    expect(b.entryHash, LedgerFields.of(b).entryHash());

    await repo.retractEvidence(a.id!, 'Blurred', DateTime(2026, 10, 12, 9));
    final list = await repo.evidence(id);
    expect(list.first.retracted, isTrue);
    expect(
      list.first.entryHash,
      a.entryHash,
      reason: 'retracting keeps the chain',
    );
    expect((await repo.evidenceCounts())[id], 1);
  });

  test('deleting a loss removes its rows', () async {
    final id = await repo.saveLoss(newLoss());
    await repo.saveEvent(
      LossEvent(
        lossId: id,
        type: EventType.report,
        occurredAt: DateTime(2026, 10, 12),
      ),
    );
    await repo.saveLine(
      WorksheetLine(
        lossId: id,
        kind: LineKind.confirmed,
        description: 'Calf',
        quantity: 1,
        unit: Unit.head,
        unitPrice: 1500,
      ),
    );
    await repo.deleteLoss(id);
    expect(await repo.loss(id), isNull);
    expect(await repo.events(id), isEmpty);
    expect(await repo.lines(id), isEmpty);
  });

  test('herds and counts', () async {
    final h = await repo.saveHerd(
      const Herd(name: 'Pairs', species: HerdSpecies.sheep, seasonYear: 2026),
    );
    await repo.saveCount(
      HerdCount(
        herdId: h,
        countedOn: DateTime(2026, 6, 1),
        kind: CountKind.turnout,
        adults: 900,
        young: 1100,
      ),
    );
    expect((await repo.herds()).single.species, HerdSpecies.sheep);
    expect((await repo.counts(h)).single.young, 1100);
    await repo.deleteHerd(h);
    expect(await repo.counts(h), isEmpty);
  });

  test('evidence service copies, hashes and records a photo', () async {
    final dir = Directory.systemTemp.createTempSync('ev_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final storage = StorageLocations(dir);
    await storage.ensure();
    final service = EvidenceService(
      repository: repo,
      storage: storage,
      location: const FixedLocation(),
    );
    final id = await repo.saveLoss(newLoss());
    final loss = (await repo.loss(id))!;
    final source = File('${dir.path}/camera.jpg')
      ..writeAsBytesSync([1, 2, 3, 4]);
    final e = await service.record(
      loss: loss,
      step: 'bite_marks',
      sourceFile: source,
      originalName: 'IMG_0001.JPG',
      capturedAt: DateTime.utc(2026, 10, 12, 8, 30),
      fix: const GpsFix(latitude: 43.1, longitude: -109.9, accuracyM: 3),
      source: EvidenceSource.camera,
      note: 'Throat',
    );
    expect(e.filePath, endsWith('_bite_marks.jpg'));
    expect(e.sha256, await sha256OfFile(source));
    expect(e.latitude, 43.1);
    expect(e.note, 'Throat');
    expect((await service.verify([e])).ok, isTrue);

    final noFix = await service.record(
      loss: loss,
      step: 'tracks',
      sourceFile: source,
      capturedAt: DateTime.utc(2026, 10, 12, 8, 31),
      fix: const GpsFix(error: 'Location services are turned off.'),
      source: EvidenceSource.library,
    );
    expect(noFix.hasLocation, isFalse);
    expect(noFix.note, contains('Location services are turned off'));
  });
}

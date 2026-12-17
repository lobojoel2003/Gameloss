import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/herd_ledger.dart';

void main() {
  const herd = Herd(
    id: 7,
    name: 'Pairs',
    species: HerdSpecies.cowCalf,
    seasonYear: 2026,
    normalLossPct: 2,
    referenceWeightLb: 560,
  );

  HerdCount count(
    CountKind kind,
    int adults,
    int young, {
    double? w,
    int day = 1,
  }) => HerdCount(
    herdId: 7,
    countedOn: DateTime(2026, 6, day),
    kind: kind,
    adults: adults,
    young: young,
    youngAvgWeightLb: w,
  );

  Loss kill(LivestockClass cls, int dead, {int herdId = 7}) => Loss(
    title: 'Kill',
    kind: LossKind.livestock,
    cause: Cause.grizzlyBear,
    stateCode: 'WY',
    discoveredAt: DateTime(2026, 8, 1),
    herdId: herdId,
    livestockClass: cls,
    headDead: dead,
    createdAt: DateTime(2026, 8, 1),
  );

  test('works out missing animals from turnout to shipping', () {
    final ledger = HerdLedger.build(
      herd,
      [
        count(CountKind.turnout, 412, 398, day: 1),
        count(CountKind.knownDeath, 2, 3, day: 2),
        count(CountKind.removed, 5, 0, day: 3),
        count(CountKind.tally, 400, 390, day: 4),
        count(CountKind.shipping, 399, 371, w: 528, day: 30),
      ],
      [
        kill(LivestockClass.calf, 2),
        kill(LivestockClass.cow, 1),
        kill(LivestockClass.calf, 9, herdId: 99),
      ],
    );
    expect(ledger.turnout.total, 810);
    expect(ledger.confirmedLosses.adults, 1);
    expect(ledger.confirmedLosses.young, 2);
    expect(ledger.expected.adults, 412 - 2 - 5 - 1);
    expect(ledger.expected.young, 398 - 3 - 2);
    expect(ledger.isShipped, isTrue);
    expect(ledger.missing.adults, 404 - 399);
    expect(ledger.missing.young, 393 - 371);
    // 2% of turnout is normal loss: 8 cows, 8 calves.
    expect(ledger.excessMissing.adults, 0);
    expect(ledger.excessMissing.young, 22 - 8);
    expect(ledger.lossRatePct, closeTo((27 + 3 + 5) / 810 * 100, 0.001));
  });

  test('works out the weight shortfall at shipping', () {
    final ledger = HerdLedger.build(herd, [
      count(CountKind.turnout, 100, 95, day: 1),
      count(CountKind.shipping, 99, 90, w: 528, day: 30),
    ], const []);
    expect(ledger.weightShortfallPerHeadLb, 32);
    expect(ledger.weighedHead, 90);
    expect(ledger.weightShortfallTotalLb, 32 * 90);
  });

  test('no shortfall when the herd shipped heavier', () {
    final ledger = HerdLedger.build(herd, [
      count(CountKind.turnout, 100, 95, day: 1),
      count(CountKind.shipping, 99, 90, w: 600, day: 30),
    ], const []);
    expect(ledger.weightShortfallPerHeadLb, 0);
  });

  test('nothing is missing before the first count', () {
    final ledger = HerdLedger.build(herd, [
      count(CountKind.turnout, 100, 95),
    ], const []);
    expect(ledger.lastCount, isNull);
    expect(ledger.missing.total, 0);
    expect(ledger.weightShortfallPerHeadLb, isNull);
  });
}

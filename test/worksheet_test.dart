import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/worksheet.dart';

import 'support/fixtures.dart';

void main() {
  const engine = WorksheetEngine();
  final rules = loadRulesFromDisk();
  final wy = rules.program('wy-wgfd-game-damage')!.valuation;
  final coWolf = rules.program('co-cpw-wolf')!.valuation;

  WorksheetLine line({
    LineKind kind = LineKind.confirmed,
    double qty = 1,
    Unit unit = Unit.head,
    double price = 1000,
    double? factor,
    FactorMode? mode,
    int? basis,
    String? source = 'Sale barn',
    DateTime? priceDate,
  }) => WorksheetLine(
    lossId: 1,
    kind: kind,
    description: 'Line',
    quantity: qty,
    unit: unit,
    unitPrice: price,
    factor: factor,
    factorMode: mode,
    basisCount: basis,
    priceSource: source,
    priceDate: priceDate,
  );

  group('missing-animal multipliers', () {
    test(
      'Wyoming total mode: confirmed x 3.5 in all, capped by known loss',
      () {
        // 1 confirmed x 3.5 = 3.5 head in all: 2.5 beyond the confirmed.
        expect(
          engine.paidMissing(
            confirmed: 1,
            documentedMissing: 15,
            factor: 3.5,
            mode: FactorMode.total,
          ),
          2.5,
        );
        // Only 1 missing: 1 + 1 = 2 known lost, so 1 beyond the confirmed.
        expect(
          engine.paidMissing(
            confirmed: 1,
            documentedMissing: 1,
            factor: 3.5,
            mode: FactorMode.total,
          ),
          1,
        );
        // 2 wolf kills x 7 = 14 in all: 12 beyond the confirmed.
        expect(
          engine.paidMissing(
            confirmed: 2,
            documentedMissing: 40,
            factor: 7,
            mode: FactorMode.total,
          ),
          12,
        );
      },
    );

    test('Colorado additional mode: up to confirmed x ratio on top', () {
      expect(
        engine.paidMissing(
          confirmed: 2,
          documentedMissing: 30,
          factor: 7,
          mode: FactorMode.additional,
        ),
        14,
      );
      expect(
        engine.paidMissing(
          confirmed: 2,
          documentedMissing: 5,
          factor: 7,
          mode: FactorMode.additional,
        ),
        5,
      );
      expect(
        engine.paidMissing(
          confirmed: 4,
          documentedMissing: 9,
          factor: 1.25,
          mode: FactorMode.additional,
        ),
        5,
      );
    });

    test('nothing is paid without a confirmed kill or a missing animal', () {
      for (final mode in FactorMode.values) {
        expect(
          engine.paidMissing(
            confirmed: 0,
            documentedMissing: 10,
            factor: 7,
            mode: mode,
          ),
          0,
        );
        expect(
          engine.paidMissing(
            confirmed: 3,
            documentedMissing: 0,
            factor: 7,
            mode: mode,
          ),
          0,
        );
      }
    });

    test('a missing line is valued at its paid quantity', () {
      final r = engine.computeLine(
        line(
          kind: LineKind.missing,
          qty: 15,
          price: 1960,
          factor: 3.5,
          mode: FactorMode.total,
          basis: 1,
        ),
        wy,
      );
      expect(r.effectiveQuantity, 2.5);
      expect(r.total, 4900);
      expect(r.explanation, contains('1 confirmed x 3.5'));
    });
  });

  test('Colorado caps each animal at \$15,000', () {
    final r = engine.computeLine(line(price: 18500), coWolf);
    expect(r.capped, isTrue);
    expect(r.effectiveUnitPrice, 15000);
    expect(r.total, 15000);
    final lb = engine.computeLine(
      line(unit: Unit.lb, qty: 100, price: 200),
      coWolf,
    );
    expect(lb.capped, isFalse);
  });

  test('totals add up and round to cents', () {
    final result = engine.compute([
      line(price: 1964.16),
      line(kind: LineKind.weightLoss, unit: Unit.lb, qty: 11872, price: 3.72),
      line(kind: LineKind.veterinary, unit: Unit.dollars, qty: 412.5, price: 1),
    ], wy);
    expect(result.total, closeTo(1964.16 + 44163.84 + 412.5, 0.001));
    expect(result.totalFor(LineKind.weightLoss), closeTo(44163.84, 0.001));
  });

  group('warnings', () {
    test('flag prices without a source or date', () {
      final r = engine.compute([line(source: null)], wy);
      expect(r.warnings.any((w) => w.contains('no price date')), isTrue);
      expect(r.warnings.any((w) => w.contains('no price source')), isTrue);
    });

    test('Wyoming prices should be dated near the claim date', () {
      final r = engine.compute(
        [line(priceDate: DateTime(2026, 7, 1))],
        wy,
        lossDate: DateTime(2026, 6, 28),
        claimFiledAt: DateTime(2026, 10, 1),
      );
      expect(r.warnings.single, contains('the claim date'));
      final ok = engine.compute(
        [line(priceDate: DateTime(2026, 9, 25))],
        wy,
        claimFiledAt: DateTime(2026, 10, 1),
      );
      expect(ok.warnings, isEmpty);
    });

    test('flag capped animals', () {
      final r = engine.compute([line(price: 20000)], coWolf);
      expect(r.warnings.any((w) => w.contains('per-head cap')), isTrue);
    });
  });

  test('value from weight and price per hundredweight', () {
    expect(WorksheetEngine.valueFromCwt(528, 372), 1964.16);
    expect(WorksheetEngine.valueFromCwt(1250, 185.5), 2318.75);
  });
}

/// Turns a herd's count book into the numbers a missing-animal claim needs.
library;

import '../domain/enums.dart';
import '../domain/models.dart';

/// Adults and young, kept together.
class HeadPair {
  const HeadPair(this.adults, this.young);
  static const zero = HeadPair(0, 0);

  final int adults;
  final int young;

  int get total => adults + young;
  HeadPair operator +(HeadPair o) =>
      HeadPair(adults + o.adults, young + o.young);
  HeadPair operator -(HeadPair o) =>
      HeadPair(adults - o.adults, young - o.young);
  HeadPair clampLow() =>
      HeadPair(adults < 0 ? 0 : adults, young < 0 ? 0 : young);
}

/// A herd's season, summarised.
class HerdLedger {
  HerdLedger._({
    required this.herd,
    required this.turnout,
    required this.removed,
    required this.knownDeaths,
    required this.confirmedLosses,
    required this.lastCount,
    required this.lastCountKind,
    required this.lastCountOn,
    required this.shippedYoungAvgWeightLb,
    required this.shippedAdultAvgWeightLb,
    required this.counts,
  });

  factory HerdLedger.build(
    Herd herd,
    List<HerdCount> counts,
    List<Loss> losses,
  ) {
    final sorted = [...counts]
      ..sort((a, b) => a.countedOn.compareTo(b.countedOn));
    var turnout = HeadPair.zero;
    var removed = HeadPair.zero;
    var deaths = HeadPair.zero;
    HerdCount? last;
    double? youngW;
    double? adultW;
    for (final c in sorted) {
      final pair = HeadPair(c.adults, c.young);
      switch (c.kind) {
        case CountKind.turnout:
          turnout += pair;
        case CountKind.removed:
          removed += pair;
        case CountKind.knownDeath:
          deaths += pair;
        case CountKind.tally:
        case CountKind.shipping:
          last = c;
          if (c.kind == CountKind.shipping) {
            youngW = c.youngAvgWeightLb ?? youngW;
            adultW = c.adultAvgWeightLb ?? adultW;
          }
      }
    }
    var confirmed = HeadPair.zero;
    for (final l in losses) {
      if (l.herdId != herd.id || l.kind != LossKind.livestock) continue;
      final young = l.livestockClass?.isYoung ?? false;
      confirmed += young ? HeadPair(0, l.headDead) : HeadPair(l.headDead, 0);
    }
    return HerdLedger._(
      herd: herd,
      turnout: turnout,
      removed: removed,
      knownDeaths: deaths,
      confirmedLosses: confirmed,
      lastCount: last == null ? null : HeadPair(last.adults, last.young),
      lastCountKind: last?.kind,
      lastCountOn: last?.countedOn,
      shippedYoungAvgWeightLb: youngW,
      shippedAdultAvgWeightLb: adultW,
      counts: List.unmodifiable(sorted),
    );
  }

  final Herd herd;
  final HeadPair turnout;
  final HeadPair removed;
  final HeadPair knownDeaths;

  /// Dead animals on losses linked to this herd.
  final HeadPair confirmedLosses;

  /// The latest range count or shipping count.
  final HeadPair? lastCount;
  final CountKind? lastCountKind;
  final DateTime? lastCountOn;
  final double? shippedYoungAvgWeightLb;
  final double? shippedAdultAvgWeightLb;
  final List<HerdCount> counts;

  bool get hasTurnout => turnout.total > 0;
  bool get isShipped => lastCountKind == CountKind.shipping;

  /// Animals that should be there if nothing else went wrong.
  HeadPair get expected =>
      (turnout - removed - knownDeaths - confirmedLosses).clampLow();

  /// Animals not accounted for at the latest count.
  HeadPair get missing =>
      lastCount == null ? HeadPair.zero : (expected - lastCount!).clampLow();

  /// Missing beyond the herd's normal non-wildlife death loss.
  HeadPair get excessMissing {
    final pct = herd.normalLossPct ?? 0;
    final normal = HeadPair(
      (turnout.adults * pct / 100).round(),
      (turnout.young * pct / 100).round(),
    );
    return (missing - normal).clampLow();
  }

  /// Death loss including missing, as a share of turnout.
  double? get lossRatePct {
    if (!hasTurnout) return null;
    final lost = missing.total + confirmedLosses.total + knownDeaths.total;
    return lost / turnout.total * 100;
  }

  /// Weight measured at shipping for the class the reference applies to.
  double? get shippedWeightLb =>
      herd.species.hasYoung ? shippedYoungAvgWeightLb : shippedAdultAvgWeightLb;

  /// Pounds lighter per head than the herd's reference weight.
  double? get weightShortfallPerHeadLb {
    final ref = herd.referenceWeightLb;
    final actual = shippedWeightLb;
    if (ref == null || actual == null) return null;
    final d = ref - actual;
    return d > 0 ? d : 0;
  }

  /// Head the weight shortfall applies to (the shipped animals).
  int get weighedHead => lastCount == null || !isShipped
      ? 0
      : (herd.species.hasYoung ? lastCount!.young : lastCount!.adults);

  /// Total pounds lost to reduced weights.
  double? get weightShortfallTotalLb {
    final per = weightShortfallPerHeadLb;
    if (per == null) return null;
    return per * weighedHead;
  }
}

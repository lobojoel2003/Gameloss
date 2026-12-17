/// The value worksheet: what a claim is worth under the state's rules.
library;

import '../core/format.dart';
import '../domain/enums.dart';
import '../domain/models.dart';
import '../domain/rules.dart';

/// A computed worksheet line.
class LineResult {
  const LineResult({
    required this.line,
    required this.effectiveQuantity,
    required this.effectiveUnitPrice,
    required this.total,
    this.capped = false,
    this.explanation,
  });

  final WorksheetLine line;

  /// Quantity after applying a missing-animal multiplier.
  final double effectiveQuantity;

  /// Unit price after applying any per-head cap.
  final double effectiveUnitPrice;
  final double total;

  /// Whether the per-head cap reduced the price.
  final bool capped;

  /// Plain-language working, e.g. "1 confirmed x 3.5 = 3.5 head ...".
  final String? explanation;
}

/// The whole worksheet.
class WorksheetResult {
  const WorksheetResult(this.lines, this.warnings);

  final List<LineResult> lines;
  final List<String> warnings;

  double get total => lines.fold(0, (s, l) => s + l.total);

  double totalFor(LineKind kind) =>
      lines.where((l) => l.line.kind == kind).fold(0, (s, l) => s + l.total);
}

String _num(double v) => quantity(v);

class WorksheetEngine {
  const WorksheetEngine();

  /// Paid head for a missing-animal line under [mode].
  ///
  /// * `total` (Wyoming): confirmed x factor head are paid in all, including
  ///   the confirmed animals, but never more than confirmed + missing. The
  ///   confirmed animals sit on their own line, so this returns the extra.
  /// * `additional` (Colorado ratio claims): up to confirmed x factor
  ///   missing head on top of the confirmed animals, never more than the
  ///   documented missing.
  double paidMissing({
    required int confirmed,
    required double documentedMissing,
    required double factor,
    required FactorMode mode,
  }) {
    if (confirmed <= 0 || documentedMissing <= 0) return 0;
    switch (mode) {
      case FactorMode.total:
        final allowed = confirmed * factor;
        final known = confirmed + documentedMissing;
        final paid = (allowed < known ? allowed : known) - confirmed;
        return paid < 0 ? 0 : paid;
      case FactorMode.additional:
        final allowed = confirmed * factor;
        return allowed < documentedMissing ? allowed : documentedMissing;
    }
  }

  LineResult computeLine(WorksheetLine line, ValuationRule? valuation) {
    var qty = line.quantity;
    String? explanation;
    if (line.usesFactor) {
      qty = paidMissing(
        confirmed: line.basisCount!,
        documentedMissing: line.quantity,
        factor: line.factor!,
        mode: line.factorMode ?? FactorMode.total,
      );
      final f = _num(line.factor!);
      explanation = (line.factorMode ?? FactorMode.total) == FactorMode.total
          ? '${line.basisCount} confirmed x $f = '
                '${_num(line.basisCount! * line.factor!)} head in all, '
                'capped at ${_num(line.basisCount! + line.quantity)} known '
                'lost; ${_num(qty)} beyond the confirmed'
          : 'Up to ${line.basisCount} confirmed x $f = '
                '${_num(line.basisCount! * line.factor!)} missing, capped at '
                '${_num(line.quantity)} documented missing';
    }
    var price = line.unitPrice;
    var capped = false;
    final cap = valuation?.capPerHead;
    if (cap != null && line.unit == Unit.head && price > cap) {
      price = cap;
      capped = true;
    }
    return LineResult(
      line: line,
      effectiveQuantity: qty,
      effectiveUnitPrice: price,
      total: _round2(qty * price),
      capped: capped,
      explanation: explanation,
    );
  }

  WorksheetResult compute(
    List<WorksheetLine> lines,
    ValuationRule? valuation, {
    DateTime? lossDate,
    DateTime? claimFiledAt,
  }) {
    final results = [for (final l in lines) computeLine(l, valuation)];
    final warnings = <String>[];
    if (valuation != null) {
      for (final r in results.where((r) => r.capped)) {
        warnings.add(
          '"${r.line.description}" is above the '
          '\$${valuation.capPerHead!.toStringAsFixed(0)} per-head cap and '
          'was reduced to it.',
        );
      }
      final target = valuation.priceDate == 'claim_filed'
          ? claimFiledAt
          : lossDate;
      for (final l in lines) {
        if (l.unit == Unit.dollars || l.kind == LineKind.veterinary) continue;
        if (l.priceDate == null) {
          if (l.unitPrice > 0) {
            warnings.add(
              '"${l.description}" has no price date. '
              '${valuation.priceDateLabel.replaceFirst('Use', 'The rule uses')}.',
            );
          }
        } else if (target != null &&
            l.priceDate!.difference(target).inDays.abs() > 14) {
          warnings.add(
            '"${l.description}" is priced more than two weeks from '
            '${valuation.priceDate == 'claim_filed' ? 'the claim date' : 'the loss date'}.',
          );
        }
        if (l.unitPrice > 0 && (l.priceSource ?? '').trim().isEmpty) {
          warnings.add(
            '"${l.description}" has no price source. Attach a sale barn '
            'report or other written valuation.',
          );
        }
      }
    }
    return WorksheetResult(results, warnings);
  }

  /// Per-head value from a weight and a price per hundredweight.
  static double valueFromCwt(double weightLb, double pricePerCwt) =>
      _round2(weightLb / 100 * pricePerCwt);
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

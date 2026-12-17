/// Everything known about one loss, with its deadlines and value worked out.
library;

import '../data/repository.dart';
import '../domain/enums.dart';
import '../domain/models.dart';
import '../domain/rules.dart';
import 'deadlines.dart';
import 'herd_ledger.dart';
import 'worksheet.dart';

class ClaimFile {
  ClaimFile({
    required this.loss,
    required this.program,
    required this.events,
    required this.evidence,
    required this.lines,
    required this.deadlines,
    required this.worksheet,
    required this.herd,
    required this.now,
  });

  final Loss loss;
  final Program? program;
  final List<LossEvent> events;
  final List<Evidence> evidence;
  final List<WorksheetLine> lines;
  final List<DeadlineStatus> deadlines;
  final WorksheetResult worksheet;
  final HerdLedger? herd;
  final DateTime now;

  LossStage get stage => stageOf(loss, events);
  DeadlineStatus? get next => const DeadlineEngine().next(deadlines);
  List<Evidence> get activeEvidence =>
      evidence.where((e) => !e.retracted).toList();
  double get claimed => worksheet.total;
  double get paid => amountPaid(events);
  double? get awarded => amountAwarded(events);
  List<String> get deliveryWarnings => deliveryWarningsFor(events);

  bool get hasMissedDeadline =>
      deadlines.any((d) => d.state == DeadlineState.missed);

  DateTime? get claimFiledAt {
    for (final e in events) {
      if (e.type == EventType.claimSent || e.type == EventType.claimReceived) {
        return e.occurredAt;
      }
    }
    return null;
  }

  /// Whether the loss has been reported to the agency.
  bool get isReported => events.any(
    (e) =>
        e.type == EventType.report ||
        e.type == EventType.noticeForm ||
        e.type == EventType.investigation,
  );
}

List<String> deliveryWarningsFor(List<LossEvent> events) =>
    deliveryWarnings(events);

/// A loss as it appears in lists.
class LossSummary {
  const LossSummary({
    required this.loss,
    required this.program,
    required this.stage,
    required this.next,
    required this.deadlines,
    required this.evidenceCount,
    required this.claimed,
    required this.paid,
  });

  final Loss loss;
  final Program? program;
  final LossStage stage;
  final DeadlineStatus? next;
  final List<DeadlineStatus> deadlines;
  final int evidenceCount;
  final double claimed;
  final double paid;

  bool get isActive => stage != LossStage.paid && stage != LossStage.closed;
}

/// Loads [ClaimFile]s and [LossSummary]s from the repository.
class ClaimLoader {
  ClaimLoader(this.repository, this.rules, this.clock);

  final GamelossRepository repository;
  final RuleCatalog rules;
  final DateTime Function() clock;

  static const _deadlines = DeadlineEngine();
  static const _worksheet = WorksheetEngine();

  Future<ClaimFile?> load(int lossId) async {
    final loss = await repository.loss(lossId);
    if (loss == null) return null;
    final now = clock();
    final program = rules.program(loss.programId);
    final events = await repository.events(lossId);
    final evidence = await repository.evidence(lossId);
    final lines = await repository.lines(lossId);
    HerdLedger? ledger;
    if (loss.herdId != null) {
      final herd = await repository.herd(loss.herdId!);
      if (herd != null) {
        ledger = HerdLedger.build(
          herd,
          await repository.counts(herd.id!),
          await repository.lossesForHerd(herd.id!),
        );
      }
    }
    final deadlines = _deadlines.evaluateAll(program, loss, events, now);
    DateTime? filed;
    for (final e in events) {
      if (e.type == EventType.claimSent) {
        filed = e.occurredAt;
        break;
      }
    }
    return ClaimFile(
      loss: loss,
      program: program,
      events: events,
      evidence: evidence,
      lines: lines,
      deadlines: deadlines,
      worksheet: _worksheet.compute(
        lines,
        program?.valuation,
        lossDate: loss.discoveredAt,
        claimFiledAt: filed ?? now,
      ),
      herd: ledger,
      now: now,
    );
  }

  Future<List<LossSummary>> summaries() async {
    final now = clock();
    final losses = await repository.losses();
    final events = await repository.allEvents();
    final evidence = await repository.evidenceCounts();
    final out = <LossSummary>[];
    for (final loss in losses) {
      final program = rules.program(loss.programId);
      final ev = events[loss.id] ?? const <LossEvent>[];
      final deadlines = _deadlines.evaluateAll(program, loss, ev, now);
      final lines = await repository.lines(loss.id!);
      out.add(
        LossSummary(
          loss: loss,
          program: program,
          stage: stageOf(loss, ev),
          next: _deadlines.next(deadlines),
          deadlines: deadlines,
          evidenceCount: evidence[loss.id] ?? 0,
          claimed: _worksheet.compute(lines, program?.valuation).total,
          paid: amountPaid(ev),
        ),
      );
    }
    return out;
  }
}

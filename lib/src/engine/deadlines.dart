/// Works out every deadline for a loss from its rule-pack program.
library;

import '../domain/enums.dart';
import '../domain/models.dart';
import '../domain/rules.dart';

/// Where a deadline stands.
enum DeadlineState {
  /// The event it counts from has not happened yet.
  waiting,

  /// Running: due in the future and not yet met.
  open,

  /// Met on time.
  met,

  /// Met, but after the due date.
  late,

  /// Passed without being met. For strict legal deadlines this usually
  /// means the claim, or that part of it, is lost.
  missed,

  /// An optional step or a best-practice reminder that passed unused.
  lapsed,
}

/// How urgent an open deadline is, for colouring countdowns.
enum Urgency { calm, soon, urgent, overdue, none }

/// One computed deadline.
class DeadlineStatus {
  const DeadlineStatus({
    required this.rule,
    required this.state,
    this.anchorAt,
    this.dueAt,
    this.satisfiedAt,
    this.daysLeft,
  });

  final DeadlineRule rule;
  final DeadlineState state;

  /// When the anchor event happened.
  final DateTime? anchorAt;

  /// The last moment the deadline can be met: 23:59:59 local time on the
  /// due date.
  final DateTime? dueAt;
  final DateTime? satisfiedAt;

  /// Whole calendar days from today to the due date (negative when past).
  final int? daysLeft;

  bool get isActionable => state == DeadlineState.open;

  Urgency get urgency {
    switch (state) {
      case DeadlineState.open:
        final d = daysLeft ?? 0;
        if (d <= 2) return Urgency.urgent;
        if (d <= 7) return Urgency.soon;
        return Urgency.calm;
      case DeadlineState.missed:
        return Urgency.overdue;
      case DeadlineState.waiting:
      case DeadlineState.met:
      case DeadlineState.late:
      case DeadlineState.lapsed:
        return Urgency.none;
    }
  }

  /// Short countdown text such as "3 days left" or "Due today".
  String get countdown {
    switch (state) {
      case DeadlineState.waiting:
        return 'Not started';
      case DeadlineState.met:
        return 'Done';
      case DeadlineState.late:
        return 'Done late';
      case DeadlineState.missed:
        return 'Missed';
      case DeadlineState.lapsed:
        return 'Passed';
      case DeadlineState.open:
        final d = daysLeft!;
        if (d == 0) return 'Due today';
        if (d == 1) return '1 day left';
        return '$d days left';
    }
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Pure deadline calculations, easy to test with a fixed [now].
class DeadlineEngine {
  const DeadlineEngine();

  /// The time an anchor happened for [loss], or null if it has not.
  DateTime? anchorTime(Anchor anchor, Loss loss, List<LossEvent> events) {
    if (anchor == Anchor.discovered) return loss.discoveredAt;
    if (anchor == Anchor.lastDamage) {
      return loss.lastDamageAt ?? loss.discoveredAt;
    }
    final type = anchor.eventType;
    DateTime? latest;
    for (final e in events) {
      if (e.type == type && (latest == null || e.occurredAt.isAfter(latest))) {
        latest = e.occurredAt;
      }
    }
    return latest;
  }

  /// Calendar due date: [days] consecutive days after the anchor's date,
  /// ending at the last moment of that day.
  DateTime dueFor(DateTime anchor, int days) {
    final d = _day(anchor.toLocal());
    return DateTime(d.year, d.month, d.day + days, 23, 59, 59, 999);
  }

  DeadlineStatus evaluate(
    DeadlineRule rule,
    Loss loss,
    List<LossEvent> events,
    DateTime now,
  ) {
    final anchorAt = anchorTime(rule.anchor, loss, events);
    if (anchorAt == null) {
      return DeadlineStatus(rule: rule, state: DeadlineState.waiting);
    }
    final dueAt = dueFor(anchorAt, rule.days);

    // The earliest qualifying event at or after the anchor's day satisfies
    // the deadline (a call made before an appeal anchor does not count).
    DateTime? satisfiedAt;
    final anchorDay = _day(anchorAt.toLocal());
    for (final e in events) {
      if (!rule.satisfiedBy.contains(e.type)) continue;
      final when = e.occurredAt;
      final countsFromAnchor =
          rule.anchor == Anchor.discovered || rule.anchor == Anchor.lastDamage
          ? true
          : !_day(when.toLocal()).isBefore(anchorDay);
      if (!countsFromAnchor) continue;
      if (satisfiedAt == null || when.isBefore(satisfiedAt)) {
        satisfiedAt = when;
      }
    }

    final daysLeft = _day(dueAt).difference(_day(now)).inDays;
    final DeadlineState state;
    if (satisfiedAt != null) {
      state = satisfiedAt.isAfter(dueAt)
          ? DeadlineState.late
          : DeadlineState.met;
    } else if (now.isAfter(dueAt)) {
      state = (rule.strict && !rule.optional && !loss.closed)
          ? DeadlineState.missed
          : DeadlineState.lapsed;
    } else if (loss.closed) {
      state = DeadlineState.lapsed;
    } else {
      state = DeadlineState.open;
    }

    return DeadlineStatus(
      rule: rule,
      state: state,
      anchorAt: anchorAt,
      dueAt: dueAt,
      satisfiedAt: satisfiedAt,
      daysLeft: daysLeft,
    );
  }

  /// All deadlines for [loss], in the order the rule pack lists them.
  List<DeadlineStatus> evaluateAll(
    Program? program,
    Loss loss,
    List<LossEvent> events,
    DateTime now,
  ) {
    if (program == null) return const [];
    return [
      for (final rule in program.deadlines) evaluate(rule, loss, events, now),
    ];
  }

  /// The next open deadline, preferring legal deadlines over reminders.
  DeadlineStatus? next(List<DeadlineStatus> all) {
    DeadlineStatus? best;
    for (final d in all) {
      if (d.state != DeadlineState.open) continue;
      if (best == null ||
          d.dueAt!.isBefore(best.dueAt!) ||
          (d.dueAt == best.dueAt && d.rule.strict && !best.rule.strict)) {
        best = d;
      }
    }
    return best;
  }
}

/// Derives where a loss stands from its timeline.
LossStage stageOf(Loss loss, List<LossEvent> events) {
  if (loss.closed) return LossStage.closed;
  bool has(EventType t) => events.any((e) => e.type == t);
  if (has(EventType.payment)) return LossStage.paid;
  final lastDecision = events
      .where(
        (e) =>
            e.type == EventType.decision ||
            e.type == EventType.arbitrationDecision,
      )
      .fold<DateTime?>(
        null,
        (a, e) => a == null || e.occurredAt.isAfter(a) ? e.occurredAt : a,
      );
  final lastDispute = events
      .where(
        (e) =>
            e.type == EventType.appealSent ||
            e.type == EventType.appealReceived ||
            e.type == EventType.arbitrationRequested,
      )
      .fold<DateTime?>(
        null,
        (a, e) => a == null || e.occurredAt.isAfter(a) ? e.occurredAt : a,
      );
  if (lastDispute != null &&
      (lastDecision == null || lastDispute.isAfter(lastDecision))) {
    return LossStage.disputed;
  }
  if (lastDecision != null) return LossStage.decided;
  if (has(EventType.claimSent) || has(EventType.claimReceived)) {
    return LossStage.claimFiled;
  }
  if (has(EventType.report) ||
      has(EventType.noticeForm) ||
      has(EventType.investigation)) {
    return LossStage.reported;
  }
  return LossStage.documenting;
}

/// Sum of payments received for a loss.
double amountPaid(List<LossEvent> events) => events
    .where((e) => e.type == EventType.payment)
    .fold(0, (sum, e) => sum + (e.amount ?? 0));

/// The most recent offer or award amount, if any.
double? amountAwarded(List<LossEvent> events) {
  LossEvent? latest;
  for (final e in events) {
    if ((e.type == EventType.decision ||
            e.type == EventType.arbitrationDecision) &&
        e.amount != null &&
        (latest == null || e.occurredAt.isAfter(latest.occurredAt))) {
      latest = e;
    }
  }
  return latest?.amount;
}

/// Warnings about deliveries that cannot be proven, given that most states
/// count a claim only when the agency receives it.
List<String> deliveryWarnings(List<LossEvent> events) {
  final warnings = <String>[];
  for (final pair in const [
    (EventType.claimSent, EventType.claimReceived, 'claim'),
    (EventType.appealSent, EventType.appealReceived, 'appeal'),
  ]) {
    final sent = events.where((e) => e.type == pair.$1).toList();
    final received = events.any((e) => e.type == pair.$2);
    if (sent.isEmpty || received) continue;
    final s = sent.first;
    if (s.method != null && !s.method!.provesReceipt) {
      warnings.add(
        'The ${pair.$3} was sent by ${s.method!.label.toLowerCase()}, which '
        'leaves no proof of delivery. Mail carriers are not agents of the '
        'agency: confirm it arrived.',
      );
    } else {
      warnings.add(
        'The ${pair.$3} is sent but not yet confirmed received. Log the '
        'delivery confirmation when you have it.',
      );
    }
  }
  return warnings;
}

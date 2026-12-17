import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/deadlines.dart';

import 'support/fixtures.dart';

void main() {
  const engine = DeadlineEngine();
  final wy = loadRulesFromDisk().program('wy-wgfd-game-damage')!;
  final report = wy.deadline('report')!;
  final claim = wy.deadline('claim')!;
  final appeal = wy.deadline('appeal')!;
  final callWarden = wy.deadline('call-warden')!;

  Loss loss({
    DateTime? discovered,
    DateTime? lastDamage,
    bool closed = false,
  }) => Loss(
    id: 1,
    title: 'Calf',
    kind: LossKind.livestock,
    cause: Cause.grizzlyBear,
    stateCode: 'WY',
    programId: wy.id,
    discoveredAt: discovered ?? DateTime(2026, 10, 1, 7, 30),
    lastDamageAt: lastDamage,
    closed: closed,
    createdAt: DateTime(2026, 10, 1),
  );

  LossEvent ev(EventType t, DateTime at) =>
      LossEvent(lossId: 1, type: t, occurredAt: at);

  group('due dates', () {
    test('count consecutive calendar days and end at midnight', () {
      final due = engine.dueFor(DateTime(2026, 10, 1, 7, 30), 15);
      expect(due, DateTime(2026, 10, 16, 23, 59, 59, 999));
    });

    test('cross month and year ends', () {
      expect(
        engine.dueFor(DateTime(2026, 12, 20, 18), 15),
        DateTime(2027, 1, 4, 23, 59, 59, 999),
      );
      expect(
        engine.dueFor(DateTime(2028, 2, 20), 10),
        DateTime(2028, 3, 1, 23, 59, 59, 999),
      );
    });
  });

  group('states', () {
    test('open with days left', () {
      final s = engine.evaluate(
        report,
        loss(),
        const [],
        DateTime(2026, 10, 4, 9),
      );
      expect(s.state, DeadlineState.open);
      expect(s.daysLeft, 12);
      expect(s.countdown, '12 days left');
      expect(s.urgency, Urgency.calm);
    });

    test('urgency rises as the due date nears', () {
      DeadlineStatus at(DateTime now) =>
          engine.evaluate(report, loss(), const [], now);
      expect(at(DateTime(2026, 10, 10)).urgency, Urgency.soon);
      expect(at(DateTime(2026, 10, 15)).urgency, Urgency.urgent);
      expect(at(DateTime(2026, 10, 16, 22)).countdown, 'Due today');
      expect(at(DateTime(2026, 10, 15, 8)).countdown, '1 day left');
    });

    test('met by a report before the due date', () {
      final s = engine.evaluate(report, loss(), [
        ev(EventType.report, DateTime(2026, 10, 2, 8)),
      ], DateTime(2026, 10, 20));
      expect(s.state, DeadlineState.met);
      expect(s.satisfiedAt, DateTime(2026, 10, 2, 8));
    });

    test('a written notice also satisfies the Wyoming report', () {
      final s = engine.evaluate(report, loss(), [
        ev(EventType.noticeForm, DateTime(2026, 10, 3)),
      ], DateTime(2026, 10, 20));
      expect(s.state, DeadlineState.met);
    });

    test('late when done after the due date', () {
      final s = engine.evaluate(report, loss(), [
        ev(EventType.report, DateTime(2026, 10, 17, 9)),
      ], DateTime(2026, 10, 20));
      expect(s.state, DeadlineState.late);
    });

    test('missed when a strict deadline passes', () {
      final s = engine.evaluate(
        report,
        loss(),
        const [],
        DateTime(2026, 10, 17),
      );
      expect(s.state, DeadlineState.missed);
      expect(s.urgency, Urgency.overdue);
    });

    test('closed losses lapse instead of missing', () {
      final s = engine.evaluate(
        report,
        loss(closed: true),
        const [],
        DateTime(2026, 10, 17),
      );
      expect(s.state, DeadlineState.lapsed);
    });

    test('best-practice reminders lapse instead of missing', () {
      final s = engine.evaluate(
        callWarden,
        loss(),
        const [],
        DateTime(2026, 10, 5),
      );
      expect(s.state, DeadlineState.lapsed);
    });

    test('the claim counts from the last damage and needs receipt', () {
      final l = loss(lastDamage: DateTime(2026, 10, 20));
      final sentOnly = engine.evaluate(claim, l, [
        ev(EventType.claimSent, DateTime(2026, 11, 1)),
      ], DateTime(2026, 11, 2));
      expect(sentOnly.state, DeadlineState.open);
      expect(sentOnly.dueAt, DateTime(2026, 12, 19, 23, 59, 59, 999));
      final received = engine.evaluate(claim, l, [
        ev(EventType.claimSent, DateTime(2026, 11, 1)),
        ev(EventType.claimReceived, DateTime(2026, 11, 4)),
      ], DateTime(2026, 11, 5));
      expect(received.state, DeadlineState.met);
    });

    test('an appeal waits for the decision and counts from the latest one', () {
      final waiting = engine.evaluate(
        appeal,
        loss(),
        const [],
        DateTime(2026, 11, 1),
      );
      expect(waiting.state, DeadlineState.waiting);
      expect(waiting.countdown, 'Not started');
      expect(waiting.rule.anchor.label, contains('decision'));

      final events = [
        ev(EventType.decision, DateTime(2026, 11, 10)),
        ev(EventType.decision, DateTime(2026, 12, 1)),
      ];
      final open = engine.evaluate(
        appeal,
        loss(),
        events,
        DateTime(2026, 12, 2),
      );
      expect(open.dueAt, DateTime(2026, 12, 31, 23, 59, 59, 999));

      // An appeal received before the latest decision does not count.
      final old = engine.evaluate(appeal, loss(), [
        ...events,
        ev(EventType.appealReceived, DateTime(2026, 11, 20)),
      ], DateTime(2026, 12, 2));
      expect(old.state, DeadlineState.open);
    });

    test('optional deadlines lapse when unused', () {
      final s = engine.evaluate(appeal, loss(), [
        ev(EventType.decision, DateTime(2026, 11, 10)),
      ], DateTime(2026, 12, 20));
      expect(s.state, DeadlineState.lapsed);
    });
  });

  test('next() prefers the soonest legal deadline', () {
    final all = engine.evaluateAll(
      wy,
      loss(),
      const [],
      DateTime(2026, 10, 1, 9),
    );
    final next = engine.next(all)!;
    expect(next.rule.id, 'call-warden');
    final later = engine.evaluateAll(
      wy,
      loss(),
      const [],
      DateTime(2026, 10, 3),
    );
    expect(engine.next(later)!.rule.id, 'report');
  });

  group('stage', () {
    test('follows the timeline', () {
      final l = loss();
      expect(stageOf(l, const []), LossStage.documenting);
      final e = <LossEvent>[ev(EventType.report, DateTime(2026, 10, 2))];
      expect(stageOf(l, e), LossStage.reported);
      e.add(ev(EventType.claimSent, DateTime(2026, 10, 20)));
      expect(stageOf(l, e), LossStage.claimFiled);
      e.add(ev(EventType.decision, DateTime(2026, 11, 20)));
      expect(stageOf(l, e), LossStage.decided);
      e.add(ev(EventType.appealSent, DateTime(2026, 11, 25)));
      expect(stageOf(l, e), LossStage.disputed);
      e.add(ev(EventType.arbitrationDecision, DateTime(2027, 1, 10)));
      expect(stageOf(l, e), LossStage.decided);
      e.add(ev(EventType.payment, DateTime(2027, 2, 1)));
      expect(stageOf(l, e), LossStage.paid);
      expect(stageOf(loss(closed: true), e), LossStage.closed);
    });
  });

  group('money and delivery', () {
    test('sums payments and finds the latest award', () {
      final e = [
        LossEvent(
          lossId: 1,
          type: EventType.decision,
          occurredAt: DateTime(2026, 11, 1),
          amount: 1000,
        ),
        LossEvent(
          lossId: 1,
          type: EventType.arbitrationDecision,
          occurredAt: DateTime(2026, 12, 1),
          amount: 1500,
        ),
        LossEvent(
          lossId: 1,
          type: EventType.payment,
          occurredAt: DateTime(2026, 12, 10),
          amount: 1000,
        ),
        LossEvent(
          lossId: 1,
          type: EventType.payment,
          occurredAt: DateTime(2026, 12, 20),
          amount: 500,
        ),
      ];
      expect(amountAwarded(e), 1500);
      expect(amountPaid(e), 1500);
    });

    test('warns about untracked mail until receipt is logged', () {
      final sent = LossEvent(
        lossId: 1,
        type: EventType.claimSent,
        occurredAt: DateTime(2026, 11, 1),
        method: ContactMethod.firstClassMail,
      );
      expect(deliveryWarnings([sent]).single, contains('no proof of delivery'));
      final tracked = LossEvent(
        lossId: 1,
        type: EventType.claimSent,
        occurredAt: DateTime(2026, 11, 1),
        method: ContactMethod.certifiedMail,
      );
      expect(deliveryWarnings([tracked]).single, contains('not yet confirmed'));
      expect(
        deliveryWarnings([
          tracked,
          LossEvent(
            lossId: 1,
            type: EventType.claimReceived,
            occurredAt: DateTime(2026, 11, 3),
          ),
        ]),
        isEmpty,
      );
    });
  });
}

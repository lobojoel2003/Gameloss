import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/engine/deadlines.dart';
import 'package:gameloss/src/services/notification_service.dart';

import 'support/fixtures.dart';

void main() {
  final wy = loadRulesFromDisk().program('wy-wgfd-game-damage')!;
  final loss = Loss(
    id: 4,
    title: 'Calf killed',
    kind: LossKind.livestock,
    cause: Cause.grizzlyBear,
    stateCode: 'WY',
    programId: wy.id,
    discoveredAt: DateTime(2026, 10, 1, 7),
    createdAt: DateTime(2026, 10, 1, 7),
  );

  test('schedules a week, two days, a day and the morning before', () {
    final now = DateTime(2026, 10, 1, 9);
    final deadlines = const DeadlineEngine().evaluateAll(
      wy,
      loss,
      const [],
      now,
    );
    final r = remindersFor(
      lossId: 4,
      lossTitle: loss.title,
      agency: 'WGFD',
      deadlines: deadlines,
      now: now,
    );
    final report = r.where((x) => x.key.startsWith('loss:4:report:')).toList();
    expect(report.map((x) => x.at), [
      DateTime(2026, 10, 9, 8),
      DateTime(2026, 10, 14, 8),
      DateTime(2026, 10, 15, 8),
      DateTime(2026, 10, 16, 7),
    ]);
    expect(report.last.title, 'Report the damage: due today');
    expect(report.first.body, contains('excluded'));
    // The one-day best-practice reminder only gets its morning-of alert.
    final call = r.where((x) => x.key.contains(':call-warden:')).toList();
    expect(call.map((x) => x.at), [DateTime(2026, 10, 2, 7)]);
  });

  test('skips reminders in the past and ids are stable', () {
    final now = DateTime(2026, 10, 15, 12);
    final deadlines = const DeadlineEngine().evaluateAll(
      wy,
      loss,
      const [],
      now,
    );
    final r = remindersFor(
      lossId: 4,
      lossTitle: loss.title,
      agency: 'WGFD',
      deadlines: deadlines,
      now: now,
    ).where((x) => x.key.startsWith('loss:4:report:'));
    expect(r.map((x) => x.at), [DateTime(2026, 10, 16, 7)]);
    final at = DateTime(2026);
    expect(
      Reminder(key: 'loss:1:report:7', at: at, title: '', body: '').id,
      Reminder(key: 'loss:1:report:7', at: at, title: 'x', body: 'y').id,
    );
    expect(
      Reminder(key: 'loss:1:report:7', at: at, title: '', body: '').id,
      isNot(Reminder(key: 'loss:1:report:2', at: at, title: '', body: '').id),
    );
  });
}

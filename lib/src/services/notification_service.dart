/// Local reminders before each open deadline.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../engine/deadlines.dart';

/// A reminder to schedule.
class Reminder {
  const Reminder({
    required this.key,
    required this.at,
    required this.title,
    required this.body,
    this.payload,
  });

  /// Stable key used to derive the notification id.
  final String key;
  final DateTime at;
  final String title;
  final String body;
  final String? payload;

  int get id => _stableHash(key);
}

int _stableHash(String s) {
  // FNV-1a, 31-bit so it fits every platform's notification id.
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

/// Builds reminders for one loss's open deadlines: a week before, two days
/// before, the day before and the morning of the due date.
List<Reminder> remindersFor({
  required int lossId,
  required String lossTitle,
  required String agency,
  required List<DeadlineStatus> deadlines,
  required DateTime now,
}) {
  final out = <Reminder>[];
  for (final d in deadlines) {
    if (d.state != DeadlineState.open || d.dueAt == null) continue;
    final dueDay = DateTime(d.dueAt!.year, d.dueAt!.month, d.dueAt!.day);
    for (final (offset, hour) in const [(7, 8), (2, 8), (1, 8), (0, 7)]) {
      if (offset >= d.rule.days) continue;
      final at = DateTime(dueDay.year, dueDay.month, dueDay.day - offset, hour);
      if (!at.isAfter(now)) continue;
      final when = switch (offset) {
        0 => 'today',
        1 => 'tomorrow',
        _ => 'in $offset days',
      };
      out.add(
        Reminder(
          key: 'loss:$lossId:${d.rule.id}:$offset',
          at: at,
          title: '${d.rule.title}: due $when',
          body: d.rule.strict
              ? '$lossTitle. ${d.rule.consequence}'
              : '$lossTitle. ${d.rule.action}',
          payload: 'loss:$lossId',
        ),
      );
    }
  }
  return out;
}

class NotificationService {
  NotificationService();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Most platforms cap pending notifications (iOS keeps 64).
  static const maxPending = 60;

  /// Scheduled notifications work on these platforms; elsewhere the
  /// countdowns stay in the app.
  bool get supported =>
      !kIsWeb &&
      (Platform.isAndroid ||
          Platform.isIOS ||
          Platform.isMacOS ||
          Platform.isWindows);

  bool get ready => _ready;

  Future<void> init({void Function(String? payload)? onTap}) async {
    if (!supported || _ready) return;
    try {
      tz_data.initializeTimeZones();
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_gameloss'),
          iOS: darwin,
          macOS: darwin,
          windows: WindowsInitializationSettings(
            appName: 'Gameloss',
            appUserModelId: 'io.github.lobojoel2003.gameloss',
            guid: '6f1c3f7e-2b6d-4f0e-9a51-6a3c2f0d8b47',
          ),
        ),
        onDidReceiveNotificationResponse: (r) => onTap?.call(r.payload),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Asks the OS for permission. Returns true when reminders can be shown.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    }
    if (Platform.isMacOS) {
      final mac = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      return await mac?.requestPermissions(alert: true, sound: true) ?? false;
    }
    return true;
  }

  /// Replaces every pending reminder with [reminders].
  Future<int> replaceAll(List<Reminder> reminders) async {
    if (!_ready) return 0;
    final sorted = [...reminders]..sort((a, b) => a.at.compareTo(b.at));
    final chosen = sorted.take(maxPending).toList();
    try {
      await _plugin.cancelAllPendingNotifications();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'deadlines',
          'Claim deadlines',
          channelDescription:
              'Reminders before wildlife damage claim '
              'deadlines',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        windows: WindowsNotificationDetails(),
      );
      for (final r in chosen) {
        await _plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          payload: r.payload,
          scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      return chosen.length;
    } catch (e) {
      debugPrint('Could not schedule reminders: $e');
      return 0;
    }
  }

  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAllPendingNotifications();
  }
}

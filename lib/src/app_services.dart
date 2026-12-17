/// Wires the database, rule packs and services together at start-up.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/database.dart';
import 'data/repository.dart';
import 'domain/rules.dart';
import 'engine/claim_file.dart';
import 'engine/deadlines.dart';
import 'services/evidence_service.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'services/packet_service.dart';
import 'services/storage.dart';

class AppServices {
  AppServices({
    required this.repository,
    required this.rules,
    required this.storage,
    required this.evidence,
    required this.notifications,
    required this.packets,
    required this.location,
    required this.version,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now {
    claims = ClaimLoader(repository, rules, this.clock);
  }

  final GamelossRepository repository;
  final RuleCatalog rules;
  final StorageLocations storage;
  final EvidenceService evidence;
  final NotificationService notifications;
  final PacketService packets;
  final LocationService location;

  /// e.g. `1.0.0 (1)`
  final String version;
  final DateTime Function() clock;
  late final ClaimLoader claims;

  /// Opens everything for the running app.
  static Future<AppServices> open() async {
    final storage = StorageLocations(await _dataRoot());
    await storage.ensure();

    final DatabaseFactory factory;
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows)) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    } else {
      factory = sqflite.databaseFactory;
    }
    final db = await factory.openDatabase(
      storage.databasePath,
      options: gamelossDatabaseOptions(),
    );
    final repository = GamelossRepository(db);
    final rules = await loadRuleCatalog(rootBundle);
    final info = await PackageInfo.fromPlatform();
    final version = info.buildNumber.isEmpty
        ? info.version
        : '${info.version} (${info.buildNumber})';
    const location = GeolocatorLocationService();
    final notifications = NotificationService();
    final services = AppServices(
      repository: repository,
      rules: rules,
      storage: storage,
      evidence: EvidenceService(
        repository: repository,
        storage: storage,
        location: location,
      ),
      notifications: notifications,
      packets: PacketService(
        storage: storage,
        fonts: await loadPacketFonts(rootBundle),
        appVersion: info.version,
      ),
      location: location,
      version: version,
    );
    await notifications.init();
    repository.changes.addListener(services._scheduleReminderRefresh);
    await services.refreshReminders();
    return services;
  }

  /// The app's private data folder. Application support is the right home
  /// on every platform; documents is only a fallback for unusual desktops.
  static Future<Directory> _dataRoot() async {
    Directory? base;
    try {
      base = await getApplicationSupportDirectory();
    } catch (_) {
      try {
        base = await getApplicationDocumentsDirectory();
      } catch (_) {
        base = null;
      }
    }
    final dir = base == null
        ? Directory(
            '${Platform.environment['HOME'] ?? Directory.systemTemp.path}'
            '${Platform.pathSeparator}.gameloss',
          )
        : Directory('${base.path}${Platform.pathSeparator}Gameloss');
    await dir.create(recursive: true);
    return dir;
  }

  bool _refreshQueued = false;
  void _scheduleReminderRefresh() {
    if (_refreshQueued) return;
    _refreshQueued = true;
    Future<void>.delayed(const Duration(milliseconds: 400), () async {
      _refreshQueued = false;
      await refreshReminders();
    });
  }

  /// Re-plans every reminder from the current data.
  Future<int> refreshReminders() async {
    if (!notifications.ready) return 0;
    final profile = await repository.profile();
    if (!profile.remindersEnabled) {
      await notifications.cancelAll();
      return 0;
    }
    final now = clock();
    final reminders = <Reminder>[];
    for (final s in await claims.summaries()) {
      if (!s.isActive) continue;
      reminders.addAll(
        remindersFor(
          lossId: s.loss.id!,
          lossTitle: s.loss.title,
          agency: s.program?.agencyShort ?? '',
          deadlines: s.deadlines
              .where((d) => d.state == DeadlineState.open)
              .toList(),
          now: now,
        ),
      );
    }
    return notifications.replaceAll(reminders);
  }
}

/// Loads every `assets/rules/*.json` file.
Future<RuleCatalog> loadRuleCatalog(AssetBundle bundle) async {
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final paths =
      manifest
          .listAssets()
          .where((a) => a.startsWith('assets/rules/') && a.endsWith('.json'))
          .toList()
        ..sort();
  final packs = <RulePack>[];
  for (final path in paths) {
    packs.add(RulePack.parse(await bundle.loadString(path), where: path));
  }
  return RuleCatalog(packs);
}

Future<PacketFonts> loadPacketFonts(AssetBundle bundle) async => PacketFonts(
  regular: await bundle.load('assets/fonts/Roboto-Regular.ttf'),
  bold: await bundle.load('assets/fonts/Roboto-Bold.ttf'),
);

/// Makes [AppServices] available to every screen.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}

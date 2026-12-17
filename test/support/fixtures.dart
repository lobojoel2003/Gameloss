/// Shared test fixtures: rule packs from disk, an in-memory database and a
/// realistic demo season used by widget tests and README screenshots.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:gameloss/src/app_services.dart';
import 'package:gameloss/src/data/database.dart';
import 'package:gameloss/src/data/repository.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/models.dart';
import 'package:gameloss/src/domain/rules.dart';
import 'package:gameloss/src/services/evidence_service.dart';
import 'package:gameloss/src/services/location_service.dart';
import 'package:gameloss/src/services/notification_service.dart';
import 'package:gameloss/src/services/packet_service.dart';
import 'package:gameloss/src/services/storage.dart';
import 'package:image/image.dart' as img;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Loads every rule pack straight from `assets/rules`.
RuleCatalog loadRulesFromDisk() {
  final dir = Directory('assets/rules');
  final packs = <RulePack>[];
  for (final f in dir.listSync().whereType<File>()) {
    if (!f.path.endsWith('.json')) continue;
    packs.add(RulePack.parse(f.readAsStringSync(), where: f.path));
  }
  return RuleCatalog(packs);
}

PacketFonts loadFontsFromDisk() => PacketFonts(
  regular: ByteData.sublistView(
    File('assets/fonts/Roboto-Regular.ttf').readAsBytesSync(),
  ),
  bold: ByteData.sublistView(
    File('assets/fonts/Roboto-Bold.ttf').readAsBytesSync(),
  ),
);

/// Opens a fresh in-memory database without isolates, so it also works
/// inside `testWidgets`' fake async zone.
Future<GamelossRepository> openTestRepository() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfiNoIsolate.openDatabase(
    inMemoryDatabasePath,
    options: gamelossDatabaseOptions(),
  );
  return GamelossRepository(db);
}

class FixedLocation implements LocationService {
  const FixedLocation([
    this.fix = const GpsFix(
      latitude: 43.0871,
      longitude: -109.8843,
      accuracyM: 4.2,
      altitudeM: 2312,
    ),
  ]);

  final GpsFix fix;

  @override
  Future<GpsFix> currentFix({
    Duration timeout = const Duration(seconds: 1),
  }) async => fix;
}

/// Builds services around an in-memory database and a temp folder.
Future<AppServices> testServices({
  required DateTime now,
  Directory? root,
  bool cameraAvailable = false,
}) async {
  final repo = await openTestRepository();
  final storage = StorageLocations(
    root ?? Directory.systemTemp.createTempSync('gameloss_test_'),
  );
  await storage.ensure();
  const location = FixedLocation();
  return AppServices(
    repository: repo,
    rules: loadRulesFromDisk(),
    storage: storage,
    evidence: EvidenceService(
      repository: repo,
      storage: storage,
      location: location,
      now: () => now,
      cameraAvailable: cameraAvailable,
    ),
    notifications: NotificationService(),
    packets: PacketService(
      storage: storage,
      fonts: loadFontsFromDisk(),
      appVersion: '1.0.0',
    ),
    location: location,
    version: '1.0.0 (1)',
    clock: () => now,
  );
}

/// The "now" used by the demo season and the README screenshots.
final demoNow = DateTime(2026, 10, 21, 9, 30);

/// Seeds a realistic season: a Wyoming cow-calf herd with grizzly losses
/// and a Colorado farm with elk and wolf damage.
Future<DemoIds> seedDemo(GamelossRepository repo) async {
  await repo.saveProfile(
    const RanchProfile(
      ownerName: 'Dana Whitaker',
      operationName: 'Sweetwater Ridge Ranch',
      address: 'PO Box 112\nPinedale, WY 82941',
      phone: '(307) 555-0148',
      brand: 'Bar W, left hip',
      defaultState: 'WY',
    ),
  );
  await repo.saveContact(
    const AgencyContact(
      stateCode: 'WY',
      name: 'Warden J. Morales',
      role: 'Game warden, Pinedale',
      phone: '(307) 555-0190',
    ),
  );
  await repo.saveContact(
    const AgencyContact(
      stateCode: 'CO',
      name: 'CPW Area 10 office',
      role: 'District wildlife manager',
      phone: '(970) 555-0123',
    ),
  );

  final herdId = await repo.saveHerd(
    const Herd(
      name: 'Upper Green pairs',
      species: HerdSpecies.cowCalf,
      seasonYear: 2026,
      stateCode: 'WY',
      allotment: 'Upper Green River allotment',
      normalLossPct: 2,
      referenceWeightLb: 560,
    ),
  );
  for (final c in [
    HerdCount(
      herdId: herdId,
      countedOn: DateTime(2026, 6, 10),
      kind: CountKind.turnout,
      adults: 412,
      young: 398,
      notes: 'Counted through the gate at Kendall',
    ),
    HerdCount(
      herdId: herdId,
      countedOn: DateTime(2026, 7, 3),
      kind: CountKind.knownDeath,
      adults: 2,
      young: 3,
      notes: 'Larkspur, Tosi basin',
    ),
    HerdCount(
      herdId: herdId,
      countedOn: DateTime(2026, 8, 2),
      kind: CountKind.tally,
      adults: 407,
      young: 386,
    ),
    HerdCount(
      herdId: herdId,
      countedOn: DateTime(2026, 10, 14),
      kind: CountKind.shipping,
      adults: 404,
      young: 371,
      youngAvgWeightLb: 528,
      notes: 'Brand inspection 26-118034',
    ),
  ]) {
    await repo.saveCount(c);
  }

  // A paid claim from early summer.
  final paidId = await repo.saveLoss(
    Loss(
      title: 'Calf killed, Beaver Creek',
      kind: LossKind.livestock,
      cause: Cause.grizzlyBear,
      stateCode: 'WY',
      programId: 'wy-wgfd-game-damage',
      discoveredAt: DateTime(2026, 7, 8, 6, 50),
      latitude: 43.1520,
      longitude: -109.9480,
      locationNote: 'Beaver Creek',
      herdId: herdId,
      livestockClass: LivestockClass.calf,
      headDead: 1,
      finding: Finding.confirmed,
      createdAt: DateTime(2026, 7, 8, 7),
    ),
  );
  for (final e in [
    LossEvent(
      lossId: paidId,
      type: EventType.report,
      occurredAt: DateTime(2026, 7, 8, 7, 20),
      method: ContactMethod.phone,
      party: 'Warden J. Morales',
    ),
    LossEvent(
      lossId: paidId,
      type: EventType.investigation,
      occurredAt: DateTime(2026, 7, 9, 10),
      method: ContactMethod.inPerson,
      party: 'Warden J. Morales',
      reference: 'PIN-26-0277',
      outcome: 'confirmed',
    ),
    LossEvent(
      lossId: paidId,
      type: EventType.claimSent,
      occurredAt: DateTime(2026, 7, 20, 11),
      method: ContactMethod.certifiedMail,
      reference: '9407 1118 9876 5432 1012 34',
    ),
    LossEvent(
      lossId: paidId,
      type: EventType.claimReceived,
      occurredAt: DateTime(2026, 7, 23, 14),
      method: ContactMethod.certifiedMail,
    ),
    LossEvent(
      lossId: paidId,
      type: EventType.decision,
      occurredAt: DateTime(2026, 8, 30, 9),
      amount: 6860,
      outcome: 'approved',
    ),
    LossEvent(
      lossId: paidId,
      type: EventType.payment,
      occurredAt: DateTime(2026, 9, 18, 9),
      amount: 6860,
      reference: 'Check 448812',
    ),
  ]) {
    await repo.saveEvent(e);
  }
  await repo.saveLine(
    WorksheetLine(
      lossId: paidId,
      kind: LineKind.confirmed,
      description: 'Calf killed (confirmed)',
      livestockClass: LivestockClass.calf,
      quantity: 1,
      unit: Unit.head,
      unitPrice: 1960,
      priceSource: 'Riverton Livestock Auction, 550-600 lb steers',
      priceDate: DateTime(2026, 7, 20),
    ),
  );
  await repo.saveLine(
    WorksheetLine(
      lossId: paidId,
      kind: LineKind.missing,
      description: 'Missing calves: grizzly bear',
      livestockClass: LivestockClass.calf,
      quantity: 6,
      unit: Unit.head,
      unitPrice: 1960,
      factor: 3.5,
      factorMode: FactorMode.total,
      basisCount: 1,
      priceSource: 'Riverton Livestock Auction, 550-600 lb steers',
      priceDate: DateTime(2026, 7, 20),
      sortOrder: 1,
    ),
  );

  // The open grizzly claim: reported and confirmed, claim not yet filed.
  final grizzlyId = await repo.saveLoss(
    Loss(
      title: 'Calf killed, Klondike Creek',
      kind: LossKind.livestock,
      cause: Cause.grizzlyBear,
      stateCode: 'WY',
      programId: 'wy-wgfd-game-damage',
      discoveredAt: DateTime(2026, 10, 12, 7, 40),
      latitude: 43.0871,
      longitude: -109.8843,
      locationNote: 'Klondike Creek',
      herdId: herdId,
      livestockClass: LivestockClass.calf,
      headDead: 1,
      finding: Finding.confirmed,
      description:
          'Calf about 520 lb, cached under dirt and sticks 30 yards into the '
          'willows. Bite marks across the neck and shoulders. Grizzly tracks '
          'in the mud by the crossing.',
      createdAt: DateTime(2026, 10, 12, 7, 45),
    ),
  );
  for (final e in [
    LossEvent(
      lossId: grizzlyId,
      type: EventType.report,
      occurredAt: DateTime(2026, 10, 12, 8, 15),
      method: ContactMethod.phone,
      party: 'Warden J. Morales',
    ),
    LossEvent(
      lossId: grizzlyId,
      type: EventType.investigation,
      occurredAt: DateTime(2026, 10, 12, 14, 30),
      method: ContactMethod.inPerson,
      party: 'Warden J. Morales',
      reference: 'PIN-26-0412',
      outcome: 'confirmed',
      notes: 'Skinned out: hemorrhage under bites on neck and withers.',
    ),
  ]) {
    await repo.saveEvent(e);
  }
  await repo.saveLine(
    WorksheetLine(
      lossId: grizzlyId,
      kind: LineKind.confirmed,
      description: 'Calf killed (confirmed)',
      livestockClass: LivestockClass.calf,
      quantity: 1,
      unit: Unit.head,
      unitPrice: 1964.16,
      priceSource: 'Riverton Livestock Auction, 528 lb at \$372/cwt',
      priceDate: DateTime(2026, 10, 20),
    ),
  );
  await repo.saveLine(
    WorksheetLine(
      lossId: grizzlyId,
      kind: LineKind.missing,
      description: 'Missing calves: grizzly bear',
      livestockClass: LivestockClass.calf,
      quantity: 14,
      unit: Unit.head,
      unitPrice: 1964.16,
      factor: 3.5,
      factorMode: FactorMode.total,
      basisCount: 1,
      priceSource: 'Riverton Livestock Auction, 528 lb at \$372/cwt',
      priceDate: DateTime(2026, 10, 20),
      sortOrder: 1,
    ),
  );
  await repo.saveLine(
    WorksheetLine(
      lossId: grizzlyId,
      kind: LineKind.weightLoss,
      description: '371 calves shipped 32 lb under the 560 lb reference',
      quantity: 11872,
      unit: Unit.lb,
      unitPrice: 3.72,
      priceSource: 'Riverton Livestock Auction, \$372/cwt',
      priceDate: DateTime(2026, 10, 20),
      sortOrder: 2,
    ),
  );

  // Colorado elk in the alfalfa: notice form due in four days.
  final elkId = await repo.saveLoss(
    Loss(
      title: 'Elk in the second-cut alfalfa',
      kind: LossKind.crop,
      cause: Cause.elk,
      stateCode: 'CO',
      programId: 'co-cpw-game-damage',
      discoveredAt: DateTime(2026, 10, 15, 17, 10),
      latitude: 40.4850,
      longitude: -106.8317,
      locationNote: 'River field',
      cropType: 'Alfalfa hay',
      acresAffected: 38,
      description: 'Herd of about 60 elk bedding in the field most nights.',
      createdAt: DateTime(2026, 10, 15, 17, 30),
    ),
  );
  await repo.saveEvent(
    LossEvent(
      lossId: elkId,
      type: EventType.report,
      occurredAt: DateTime(2026, 10, 16, 8, 5),
      method: ContactMethod.phone,
      party: 'CPW Area 10 office',
    ),
  );

  // Colorado wolf kill found yesterday: not reported yet.
  final wolfId = await repo.saveLoss(
    Loss(
      title: 'Cow killed, Arapaho Flats',
      kind: LossKind.livestock,
      cause: Cause.wolf,
      stateCode: 'CO',
      programId: 'co-cpw-wolf',
      discoveredAt: DateTime(2026, 10, 20, 16, 20),
      latitude: 40.6550,
      longitude: -106.3300,
      locationNote: 'Arapaho Flats',
      livestockClass: LivestockClass.cow,
      headDead: 1,
      createdAt: DateTime(2026, 10, 20, 16, 25),
    ),
  );

  return DemoIds(
    herdId: herdId,
    paidId: paidId,
    grizzlyId: grizzlyId,
    elkId: elkId,
    wolfId: wolfId,
  );
}

/// Adds three field photos to the open grizzly loss.
Future<void> seedDemoPhotos(AppServices services, DemoIds ids) async {
  final loss = (await services.repository.loss(ids.grizzlyId))!;
  final tmp = Directory.systemTemp.createTempSync('demo_photos_');
  const steps = ['scene', 'carcass', 'identity'];
  for (final (i, step) in steps.indexed) {
    final photo = img.Image(width: 640, height: 480);
    for (var y = 0; y < photo.height; y++) {
      final sky = y < 200;
      final t = y / photo.height;
      final c = sky
          ? img.ColorRgb8(150 + (60 * t).round(), 180, 205)
          : img.ColorRgb8(105 - i * 10, 112 - (30 * t).round(), 70);
      for (var x = 0; x < photo.width; x++) {
        photo.setPixel(x, y, c);
      }
    }
    final file = File('${tmp.path}/$step.jpg')
      ..writeAsBytesSync(img.encodeJpg(photo, quality: 80));
    await services.evidence.record(
      loss: loss,
      step: step,
      sourceFile: file,
      capturedAt: DateTime(2026, 10, 12, 7, 52 + i * 3),
      fix: GpsFix(
        latitude: 43.0871 + i * 0.00004,
        longitude: -109.8843,
        accuracyM: 3.8 + i,
        altitudeM: 2312,
      ),
      source: EvidenceSource.camera,
    );
  }
}

class DemoIds {
  const DemoIds({
    required this.herdId,
    required this.paidId,
    required this.grizzlyId,
    required this.elkId,
    required this.wolfId,
  });

  final int herdId;
  final int paidId;
  final int grizzlyId;
  final int elkId;
  final int wolfId;
}

/// Loads the bundled fonts so widget screenshots show real text.
Future<void> loadAppFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    'assets/fonts/Roboto-Regular.ttf',
    'assets/fonts/Roboto-Medium.ttf',
    'assets/fonts/Roboto-Bold.ttf',
  ]);
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final icons = File(
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    await load('MaterialIcons', [icons.path]);
  }
}

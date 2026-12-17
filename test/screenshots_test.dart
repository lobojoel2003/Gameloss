/// Renders the README screenshots from the demo season.
///
///   flutter test --tags screenshots --run-skipped --update-goldens
@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/app.dart';
import 'package:gameloss/src/app_services.dart';
import 'package:gameloss/src/ui/screens/herds_screen.dart';
import 'package:gameloss/src/ui/screens/home_shell.dart';
import 'package:gameloss/src/ui/screens/loss_detail_screen.dart';
import 'package:gameloss/src/ui/screens/rules_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fixtures.dart';

void main() {
  late AppServices services;
  late DemoIds ids;

  setUpAll(loadAppFonts);

  setUp(() async {
    services = await testServices(now: demoNow, cameraAvailable: true);
    ids = await seedDemo(services.repository);
    await seedDemoPhotos(services, ids);
  });

  tearDown(() => services.repository.close());

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget Function() home, {
    Brightness brightness = Brightness.light,
    Future<void> Function()? before,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    debugDisableShadows = false;
    await tester.pumpWidget(GamelossApp(services: services, home: home()));
    await tester.pumpAndSettle();
    if (before != null) {
      await before();
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/$name.png'),
    );
    debugDisableShadows = true;
  }

  testWidgets('today', (t) => shoot(t, 'today', () => const HomeShell()));

  testWidgets(
    'today-dark',
    (t) => shoot(
      t,
      'today-dark',
      () => const HomeShell(),
      brightness: Brightness.dark,
    ),
  );

  testWidgets(
    'call',
    (t) => shoot(t, 'call', () => LossDetailScreen(lossId: ids.wolfId)),
  );

  testWidgets(
    'clock',
    (t) => shoot(t, 'clock', () => LossDetailScreen(lossId: ids.elkId)),
  );

  testWidgets(
    'evidence',
    (t) => shoot(
      t,
      'evidence',
      () => LossDetailScreen(lossId: ids.grizzlyId, initialTab: 1),
    ),
  );

  testWidgets(
    'timeline',
    (t) => shoot(
      t,
      'timeline',
      () => LossDetailScreen(lossId: ids.paidId, initialTab: 2),
    ),
  );

  testWidgets(
    'worksheet',
    (t) => shoot(
      t,
      'worksheet',
      () => LossDetailScreen(lossId: ids.grizzlyId, initialTab: 3),
    ),
  );

  testWidgets(
    'herd',
    (t) => shoot(t, 'herd', () => HerdDetailScreen(herdId: ids.herdId)),
  );

  testWidgets(
    'rules',
    (t) => shoot(
      t,
      'rules',
      () => ProgramScreen(
        program: services.rules.program('wy-wgfd-game-damage')!,
      ),
    ),
  );

  test('sample packet', () async {
    final file = (await services.claims.load(ids.grizzlyId))!;
    final packet = await services.packets.build(
      file,
      await services.repository.profile(),
      now: demoNow,
    );
    final out = Directory('docs/sample')..createSync(recursive: true);
    packet.pdf.copySync('${out.path}/sample-claim-packet.pdf');
    packet.zip.copySync('${out.path}/sample-claim-packet.zip');
  });
}

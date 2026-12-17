import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/app.dart';
import 'package:gameloss/src/app_services.dart';
import 'package:gameloss/src/ui/screens/home_shell.dart';
import 'package:gameloss/src/ui/screens/loss_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fixtures.dart';

void main() {
  late AppServices services;
  late DemoIds ids;

  setUp(() async {
    services = await testServices(now: demoNow);
    ids = await seedDemo(services.repository);
  });

  tearDown(() => services.repository.close());

  Finder vertical() => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 150, scrollable: vertical());

  Future<void> pumpApp(WidgetTester tester, {Widget? home}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GamelossApp(services: services, home: home));
    await tester.pumpAndSettle();
  }

  testWidgets('Today shows what is due and how the season stands', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.textContaining('Good morning, Dana'), findsOneWidget);
    expect(find.text('Open losses'), findsWidgets);
    expect(find.text('File the Notice of Loss'), findsWidgets);
    expect(find.text('4 days left'), findsWidgets);
    expect(find.text(r'$6,860'), findsOneWidget, reason: 'paid to date');
  });

  testWidgets('an unreported wolf kill asks you to call CPW', (tester) async {
    await pumpApp(tester, home: LossDetailScreen(lossId: ids.wolfId));
    expect(
      find.text('Call your CPW area office or district wildlife manager'),
      findsNothing,
    );
    expect(find.textContaining('Call '), findsWidgets);
    expect(find.text('Call CPW Area 10 office'), findsOneWidget);
    expect(find.text('Log the report'), findsOneWidget);
    await scrollTo(tester, find.text('File the Notice of Loss'));
    expect(find.text('File the Notice of Loss'), findsOneWidget);
    expect(find.text('9 days left'), findsOneWidget);
  });

  testWidgets('logging the report updates the clock', (tester) async {
    await pumpApp(tester, home: LossDetailScreen(lossId: ids.wolfId));
    await tester.ensureVisible(find.text('Log the report'));
    await tester.tap(find.text('Log the report'));
    await tester.pumpAndSettle();
    expect(find.text('Log an event'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Log the report'), findsNothing);
    final events = await services.repository.events(ids.wolfId);
    expect(events.single.party, 'CPW Area 10 office');
  });

  testWidgets('the worksheet totals the grizzly claim', (tester) async {
    await pumpApp(
      tester,
      home: LossDetailScreen(lossId: ids.grizzlyId, initialTab: 3),
    );
    // 1,964.16 + 2.5 x 1,964.16 + 11,872 lb x 3.72
    expect(find.text(r'$51,038.40'), findsOneWidget);
    expect(find.textContaining('1 confirmed x 3.5'), findsOneWidget);
  });

  testWidgets('the evidence tab lists the guided steps', (tester) async {
    await pumpApp(
      tester,
      home: LossDetailScreen(lossId: ids.grizzlyId, initialTab: 1),
    );
    expect(find.text('0 of 5 key photos'), findsOneWidget);
    expect(find.text('The scene'), findsOneWidget);
    await scrollTo(tester, find.text('Bite marks and wounds'));
    expect(find.text('Bite marks and wounds'), findsOneWidget);
  });

  testWidgets('recording a loss opens its evidence steps', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Record a loss'));
    await tester.pumpAndSettle();
    expect(find.text('Record a loss'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Place'),
      'Dutch Joe',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and start photos'));
    await tester.pumpAndSettle();
    expect(find.text('Photo steps'), findsOneWidget);
    final losses = await services.repository.losses();
    final created = losses.firstWhere((l) => l.locationNote == 'Dutch Joe');
    expect(created.title, 'Calf killed, Dutch Joe');
    expect(created.programId, 'wy-wgfd-game-damage');
    expect(created.latitude, 43.0871);
  });

  testWidgets('herds show the missing count', (tester) async {
    await pumpApp(tester, home: const HomeShell(initialIndex: 2));
    expect(find.text('Upper Green pairs'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
  });

  testWidgets('rules list both states with their programs', (tester) async {
    await pumpApp(tester, home: const HomeShell(initialIndex: 3));
    expect(find.text('Colorado'), findsOneWidget);
    await scrollTo(tester, find.text('WGFD: Game damage claims'));
    expect(find.text('Wyoming'), findsOneWidget);
    await tester.tap(find.text('WGFD: Game damage claims'));
    await tester.pumpAndSettle();
    expect(find.text('Report the damage'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
  });
}

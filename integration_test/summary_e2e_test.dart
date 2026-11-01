// End-to-end run of the weekly politics summary and the restyled app, on a
// device or simulator, against the API in api_constants.dart:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/summary_e2e_test.dart -d <device>
//
// Screenshots land in build/screenshots/.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
import 'package:in_election/features/summary/presentation/pages/summary_event_page.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name) async {
    // Let photographs arrive and animations settle before the picture.
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot(name);
  }

  Future<void> until(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  Future<void> start(
    WidgetTester tester, {
    required bool onboarded,
    String theme = 'dark',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', onboarded);
    await prefs.setBool('preferences_offered', onboarded);
    await prefs.setString('theme_mode', theme);
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await tester.pumpWidget(const InElectionApp());
    await tester.pump(const Duration(seconds: 1));
  }

  /// pumpAndSettle, but giving up after a few seconds: the home feed has an
  /// animation that never settles.
  Future<void> settle(WidgetTester tester) async {
    try {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 6),
      );
    } on FlutterError {
      // Still animating; good enough to carry on.
    }
  }

  Offset center(WidgetTester tester) {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    return Offset(size.width / 2, size.height / 2);
  }

  Future<void> swipe(WidgetTester tester, Offset by) async {
    await tester.flingFrom(center(tester), by, 1400);
    await settle(tester);
  }

  void setTheme(WidgetTester tester, ThemeMode mode) {
    final context = tester.element(find.byType(Navigator).first);
    context.read<ReelBloc>().add(ReelThemeModeChanged(mode));
  }

  testWidgets('sign-in screens sit on the background artwork', (tester) async {
    await start(tester, onboarded: false);
    await shot(tester, '00_welcome');
  });

  testWidgets('weekly and daily summary, end to end', (tester) async {
    await start(tester, onboarded: true);

    // Home, with the summary button in the middle of the bottom menu.
    final pill = find.bySemanticsLabel('This week in politics');
    await until(tester, pill);
    // The first story, so the picture shows the artwork behind a real article.
    await until(tester, find.byType(ImmersiveArticleView));
    await shot(tester, '01_home_dark');

    // 1. The week's summary.
    await tester.tap(pill);
    await until(tester, find.textContaining('in Indian', findRichText: true));
    expect(find.text('Key Events'), findsOneWidget);
    expect(find.text('Major Leaders'), findsOneWidget);
    expect(find.textContaining('This Week', findRichText: true), findsWidgets);
    await shot(tester, '02_week_cover');

    // 2. Swipe sideways into its top events.
    await swipe(tester, const Offset(-320, 0));
    await until(tester, find.text('TOP EVENT'));
    expect(find.text('1 / 10'), findsOneWidget);
    await shot(tester, '03_event_1');

    await tester.tap(find.byTooltip('Next event').first);
    await settle(tester);
    expect(find.text('2 / 10'), findsOneWidget);
    await shot(tester, '04_event_2');

    // 3. Swipe up on an event for its details.
    await swipe(tester, const Offset(0, -320));
    await until(tester, find.text('Event Details'));
    expect(find.byType(SummaryEventPage), findsOneWidget);
    await shot(tester, '05_details');
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await settle(tester);
    await shot(tester, '06_details_scrolled');

    await tester.tap(find.byTooltip('Back'));
    await settle(tester);

    // Walk the events: open a leader's profile from one that names a leader,
    // and from one whose related events include another of the top ten, jump
    // to it.
    var leaderShown = false;
    var jumped = false;
    for (var i = 0; i < 10 && !(leaderShown && jumped); i++) {
      // The rank badge sits on the event's tap target, which opens it.
      await tester.tap(
        find.textContaining(RegExp(r'^(TOP EVENT|EVENT \d+)$')).first,
      );
      await settle(tester);
      if (find.byType(SummaryEventPage).evaluate().isEmpty) continue;
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await settle(tester);
      if (!leaderShown && find.text('Related Leaders').evaluate().isNotEmpty) {
        leaderShown = true;
        await shot(tester, '08_details_leaders');
        final leader = find.ancestor(
          of: find.byType(ClipOval),
          matching: find.byType(InkWell),
        );
        await tester.tap(leader.first);
        await tester.pump(const Duration(seconds: 4));
        await shot(tester, '09_leader_profile');
        await tester.pageBack();
        await settle(tester);
      }
      final ranked = find.textContaining(RegExp(r'^#\d+$'));
      if (!jumped && ranked.evaluate().isNotEmpty) {
        await tester.ensureVisible(ranked.first);
        await settle(tester);
        await shot(tester, '07_related_events');
        final label = (ranked.evaluate().first.widget as Text).data!;
        await tester.tap(ranked.first);
        await settle(tester);
        expect(find.byType(SummaryEventPage), findsNothing);
        expect(find.text('${label.substring(1)} / 10'), findsOneWidget);
        jumped = true;
        await shot(tester, '07b_related_jump');
        continue;
      }
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      final next = find.byTooltip('Next event');
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.first);
      await settle(tester);
    }
    expect(leaderShown, isTrue, reason: 'some event names a leader');
    expect(jumped, isTrue, reason: 'some event relates to another top event');

    // Back to the week's summary, then up for the week before.
    await tester.tap(find.byTooltip('Back to the summary').first);
    await settle(tester);
    await until(tester, find.text('Key Events'));
    await swipe(tester, const Offset(0, -420));
    await until(tester, find.textContaining('Last Week', findRichText: true));
    await shot(tester, '10_last_week');

    // The day view, from the switch.
    await tester.tap(find.byTooltip('Week or day'));
    await settle(tester);
    await tester.tap(find.text('Daily summary'));
    await settle(tester);
    await until(tester, find.text('Daily Politics'));
    await until(tester, find.text('Key Events'));
    await shot(tester, '11_day_cover');
    await swipe(tester, const Offset(0, -420));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '12_day_before');
    await swipe(tester, const Offset(-320, 0));
    await until(tester, find.text('TOP EVENT'));
    await shot(tester, '13_day_event');

    // Close the summary.
    await tester.tap(find.byTooltip('Back to the summary').first);
    await settle(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.byType(NewsSummaryPage), findsNothing);

    // The rest of the app on the background artwork.
    await tester.tap(find.text('Map'));
    await tester.pump(const Duration(seconds: 5));
    await shot(tester, '14_map_dark');
    await tester.tap(find.text('Elections'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('This week in Indian politics'), findsOneWidget);
    await shot(tester, '15_explore_dark');
    await tester.tap(find.text('You'));
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '16_you_dark');

    // And in the light theme.
    setTheme(tester, ThemeMode.light);
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '17_you_light');
    await tester.tap(find.text('Map'));
    await tester.pump(const Duration(seconds: 4));
    await shot(tester, '18_map_light');
    await tester.tap(find.text('Elections'));
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '19_explore_light');
    await tester.tap(find.text('This week in Indian politics'));
    await until(tester, find.text('Key Events'));
    await shot(tester, '20_summary_from_explore_light');
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    await tester.tap(find.text('Home'));
    await tester.pump(const Duration(seconds: 3));
    await shot(tester, '21_home_light');
  });
}

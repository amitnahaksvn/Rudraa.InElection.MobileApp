// App Store screenshots, taken on a device or simulator against the live API:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/store_screenshots_test.dart -d <device>
//
// Run on an iPhone 17 Pro Max simulator for the 6.9" size. Screenshots land in
// build/screenshots/. Each screen is its own step, so one that fails to load
// is skipped rather than ending the run.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot(name);
  }

  Future<bool> until(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) return true;
    }
    debugPrint('STORE: timed out waiting for $finder');
    return false;
  }

  Future<void> settle(WidgetTester tester) async {
    try {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 6),
      );
    } on FlutterError {
      // The home feed never settles.
    }
  }

  Future<void> step(String name, Future<void> Function() body) async {
    try {
      await body();
      debugPrint('STORE: $name done');
    } catch (e) {
      debugPrint('STORE: $name skipped: $e');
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

  testWidgets('store screenshots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setString('theme_mode', 'dark');
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await tester.pumpWidget(const InElectionApp());
    await tester.pump(const Duration(seconds: 1));

    await step('feed', () async {
      await until(tester, find.byType(ImmersiveArticleView));
      await tester.pump(const Duration(seconds: 4));
      for (var i = 0; i < 10; i++) {
        await shot(tester, 'feed_$i');
        final sofar = find.textContaining('Story so far').hitTestable();
        if (sofar.evaluate().isNotEmpty) {
          await tester.tap(sofar.first);
          await tester.pump(const Duration(seconds: 8));
          await shot(tester, 'sofar_$i');
          final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
          nav.maybePop();
          await tester.pump(const Duration(seconds: 2));
        }
        await swipe(tester, const Offset(0, -420));
        await tester.pump(const Duration(seconds: 3));
      }
    });

    await step('summary', () async {
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height - 83));
      await tester.pump(const Duration(seconds: 20));
      await shot(tester, 'day_cover');
      await tester.tap(find.text('Weekly').first);
      await tester.pump(const Duration(seconds: 20));
      await shot(tester, 'week_cover');
      await swipe(tester, const Offset(-320, 0));
      await tester.pump(const Duration(seconds: 5));
      for (var i = 1; i <= 4; i++) {
        await shot(tester, 'week_event_$i');
        final next = find.byTooltip('Next event');
        if (next.evaluate().isEmpty) break;
        await tester.tap(next.first);
        await tester.pump(const Duration(seconds: 4));
      }
    });
  });
}

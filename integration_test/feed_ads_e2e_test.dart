// On a simulator, against an API with ads on (Ads__Enabled=true, Ads__EveryN=5):
// an ad page follows every 5 stories, real AdMob test ads and direct ads both
// render, and a plain swipe moves on past each one.
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/feed_ads_e2e_test.dart -d <device>
//
// While it rests on an ad it prints "E2E_AD_ON_SCREEN <n>" and waits, so a
// simulator screenshot (`xcrun simctl io booted screenshot`) can catch the
// native AdMob view, which Flutter's own screenshot may leave blank.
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
import 'package:in_election/features/ads/data/ads_config.dart';
import 'package:in_election/features/ads/presentation/feed_ad_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, [int ms = 1200]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> until(WidgetTester tester, bool Function() done) async {
    final end = DateTime.now().add(const Duration(seconds: 40));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (done()) return;
    }
    throw TestFailure('Timed out');
  }

  testWidgets('ads every 5 stories, swiped past freely', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setString('theme_mode', 'light');
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await AdsConfig.load();
    expect(
      AdsConfig.current.value.enabled,
      isTrue,
      reason: 'run the API with Ads__Enabled=true',
    );
    expect(AdsConfig.current.value.everyN, 5);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await tester.pumpWidget(const InElectionApp());
    await until(
      tester,
      () => find.byType(ImmersiveArticleView).evaluate().isNotEmpty,
    );
    ReelBloc bloc() =>
        tester.element(find.byType(Navigator).first).read<ReelBloc>();
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final mid = Offset(size.width / 2, size.height * 0.55);
    // Give the first ads time to load before their slot comes up.
    await wait(tester, 6000);

    for (var ad = 1; ad <= 2; ad++) {
      final startStory = bloc().state.activeIndex;
      // Swipe until an ad page is on screen, counting the stories passed.
      var swipes = 0;
      while (find.byKey(FeedAdPage.labelKey).hitTestable().evaluate().isEmpty) {
        await tester.flingFrom(mid, const Offset(0, -300), 1500);
        await wait(tester, 1500);
        swipes++;
        expect(
          swipes,
          lessThanOrEqualTo(6),
          reason: 'an ad within every 5 stories',
        );
      }
      final storiesBefore = bloc().state.activeIndex;
      debugPrint(
        'E2E_AD_ON_SCREEN $ad after story ${storiesBefore + 1} '
        '(from ${startStory + 1}, $swipes swipes)',
      );
      expect(
        (storiesBefore + 1) % 5,
        0,
        reason: 'the ad follows story 5, 10, ...',
      );
      await wait(tester, 7000); // screenshot window
      // One plain swipe moves past it, onto the next story.
      await tester.flingFrom(mid, const Offset(0, -300), 1500);
      await wait(tester, 1500);
      expect(find.byKey(FeedAdPage.labelKey).hitTestable(), findsNothing);
      expect(bloc().state.activeIndex, storiesBefore + 1);
      debugPrint('E2E_PAST_AD $ad on story ${bloc().state.activeIndex + 1}');
    }
  });
}

// Runs the real app against the live API in Hindi, then switches to Telugu and
// Odia from You > Language, checking that the news and the labels both change:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/languages_e2e_test.dart -d <device>
//
// Screenshots land in build/screenshots/lang_<code>_<screen>.png.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_bottom_nav.dart';

final _scripts = {
  'hi': RegExp('[ऀ-ॿ]'),
  'te': RegExp('[ఀ-౿]'),
  'or': RegExp('[଀-୿]'),
};

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The headline of the story on screen.
  String headline(WidgetTester tester) {
    final texts = find.descendant(
      of: find.byKey(ImmersiveArticleView.storyPanelKey).first,
      matching: find.byType(Text),
    );
    return texts.evaluate().map((e) => (e.widget as Text).data ?? '').firstWhere(
      (t) => t.length > 20,
      orElse: () => '',
    );
  }

  Future<void> feedIn(WidgetTester tester, String code) async {
    await waitFor(tester, find.byKey(ImmersiveArticleView.storyPanelKey));
    // The reload after a language change: wait until the headline is in it.
    for (var i = 0; i < 300 && !_scripts[code]!.hasMatch(headline(tester)); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await wait(tester, 30);
    debugPrint('LANG $code headline: ${headline(tester)}');
    expect(_scripts[code]!.hasMatch(headline(tester)), isTrue,
        reason: 'feed headline is not in $code');
    await binding.takeScreenshot('lang_${code}_feed');
  }

  Future<void> switchTo(WidgetTester tester, String you, String language,
      String nativeName, String code, String home) async {
    await tester.tap(find.text(you).last);
    await wait(tester, 20);
    final tile = find.text(language);
    await tester.ensureVisible(tile.first);
    await wait(tester, 5);
    await binding.takeScreenshot('lang_${code}_before_you');
    await tester.tap(tile.first);
    await wait(tester, 15);
    await tester.tap(find.text(nativeName).last);
    await wait(tester, 20);
    await binding.takeScreenshot('lang_${code}_you');
    await tester.tap(find.text(home).last);
    await wait(tester, 10);
  }

  testWidgets('news and labels follow the chosen language', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setString('theme_mode', 'dark');
    await prefs.setString('app_language', 'hi');
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await initializeDateFormatting();
    Intl.defaultLocale = OnboardingStorage.languageCode;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    await tester.pumpWidget(const InElectionApp());
    await feedIn(tester, 'hi');
    expect(find.text('होम'), findsWidgets);

    // Hindi -> Telugu from You > भाषा.
    await switchTo(tester, 'आप', 'भाषा', 'తెలుగు', 'te', 'హోమ్');
    await feedIn(tester, 'te');

    // Telugu -> Odia, then the day's summary in Odia.
    await switchTo(tester, 'మీరు', 'భాష', 'ଓଡ଼ିଆ', 'or', 'ହୋମ୍');
    await feedIn(tester, 'or');
    expect(find.bySemanticsLabel('ଆଜିର ରାଜନୀତି'), findsOneWidget);
    await tester.tap(find.byType(ReelSummaryButton));
    await wait(tester, 150);
    await binding.takeScreenshot('lang_or_summary');
    expect(tester.takeException(), isNull);
  });
}

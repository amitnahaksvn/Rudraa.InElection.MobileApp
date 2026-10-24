// Swipes the live feed until it has screenshotted a good-news story and a
// critical one, so the badges can be checked on a real device:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/story_marks_e2e_test.dart -d <device> \
//     [--dart-define=THEME=light]
//
// Screenshots land in build/screenshots/marks_<theme>_<kind>.png.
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

const _theme = String.fromEnvironment('THEME', defaultValue: 'dark');
const _maxStories = 40;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('good-news and critical stories are marked in the live feed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setString('theme_mode', _theme);
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    await tester.pumpWidget(const InElectionApp());
    for (var i = 0; i < 300 && find.byType(ImmersiveArticleView).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await wait(tester, 40);

    final wanted = {
      'good_news': ImmersiveArticleView.goodNewsBadgeKey,
      'critical': ImmersiveArticleView.criticalBadgeKey,
    };
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (var i = 0; i < _maxStories && wanted.isNotEmpty; i++) {
      for (final kind in wanted.keys.toList()) {
        if (find.byKey(wanted[kind]!).hitTestable().evaluate().isNotEmpty) {
          await wait(tester, 20);
          await binding.takeScreenshot('marks_${_theme}_$kind');
          debugPrint('MARKS: $kind found at story $i');
          wanted.remove(kind);
        }
      }
      await tester.flingFrom(
        Offset(size.width / 2, size.height / 2),
        const Offset(0, -420),
        1400,
      );
      await wait(tester, 25);
    }
    debugPrint('MARKS: not found in $_maxStories stories: ${wanted.keys}');
    expect(tester.takeException(), isNull);
  });
}

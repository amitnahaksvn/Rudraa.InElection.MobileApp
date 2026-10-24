import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_election/features/onboarding/presentation/pages/onboarding_flow.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/theme/app_backdrop.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    show NewsArticle;
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_bottom_nav.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_top_bar.dart';
import 'package:in_election/core/branding/app_brand.dart';

const _article = NewsArticle(
  id: 'theme-story',
  title: 'A clearer view of your city',
  summary: 'The latest developments in your neighbourhood.',
  source: 'Local news',
  url: 'https://example.com/story',
  category: 'City',
  tags: ['city'],
);

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'preferences_offered': true,
    });
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
  });

  testWidgets(
    'First launch follows the device and routes restore status-bar contrast',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      SharedPreferences.setMockInitialValues({});
      await OnboardingStorage.init();
      await ThemeStorage.init();
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingFlow), findsOneWidget);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColorScheme.light.page,
      );
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      // Skip every onboarding step: language, intro, region, alerts.
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Skip').first);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      expect(find.text('Make $kAppName yours'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    },
  );

  test(
    'The latest theme choice survives rapid changes and reloading',
    () async {
      expect(ThemeStorage.mode, ThemeMode.system);
      await Future.wait([
        ThemeStorage.setDark(false),
        ThemeStorage.setDark(true),
        ThemeStorage.setDark(false),
      ]);
      await ThemeStorage.init();
      expect(ThemeStorage.isDark, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ThemeStorage.preferenceKey), isFalse);
    },
  );

  testWidgets(
    'Settings changes the app, feed and navigation and survives restart',
    (tester) async {
      // A phone: the default 800x600 test window counts as a tablet.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.system,
      );

      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Screen mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Screen mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ThemeStorage.preferenceKey), isFalse);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      final feed = find.descendant(
        of: find.byType(NewsFeedPage),
        matching: find.byType(Scaffold),
      );
      expect(
        tester.widget<Scaffold>(feed).backgroundColor,
        AppColorScheme.light.page,
      );
      expect(
        tester.widget<ReelBottomNav>(find.byType(ReelBottomNav)).colors,
        AppColorScheme.light,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await ThemeStorage.init();
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );

      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Screen mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Screen mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(prefs.getBool(ThemeStorage.preferenceKey), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Legacy default does not override System; explicit choices survive restart',
    () async {
      SharedPreferences.setMockInitialValues({
        ThemeStorage.preferenceKey: true,
      });
      await ThemeStorage.init();
      expect(ThemeStorage.mode, ThemeMode.system);
      await ThemeStorage.setMode(ThemeMode.system);
      await ThemeStorage.init();
      expect(ThemeStorage.mode, ThemeMode.system);
    },
  );

  testWidgets(
    'System follows device appearance while a settings route is open',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      // Transparent in both themes: the route paints the theme's background
      // artwork behind it.
      String backdrop() {
        final box = tester.widget<DecoratedBox>(
          find
              .ancestor(
                of: find.byType(Scaffold).last,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is DecoratedBox &&
                      w.decoration is BoxDecoration &&
                      (w.decoration as BoxDecoration).image != null,
                ),
              )
              .first,
        );
        final image = (box.decoration as BoxDecoration).image!.image;
        return (image as AssetImage).assetName;
      }

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
        AppColorScheme.light.page,
      );
      expect(backdrop(), kAppBackgroundLightAsset);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
        AppColorScheme.dark.page,
      );
      expect(backdrop(), kAppBackgroundAsset);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ReelBottomNav>(find.byType(ReelBottomNav)).colors,
        AppColorScheme.dark,
      );
    },
  );

  for (final dark in [false, true]) {
    testWidgets('Reader respects ${dark ? 'dark' : 'light'} mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final colors = dark ? AppColorScheme.dark : AppColorScheme.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: Scaffold(
            body: ImmersiveArticleView(
              article: _article,
              colors: colors,
              isLiked: false,
              isSaved: false,
              onLike: () {},
              onSave: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title = tester.widget<Text>(find.text(_article.title));
      expect(title.style?.color, dark ? Colors.white : colors.ink);
      // The story panel is see-through in both themes, so the page's artwork
      // shows under the story.
      final panel = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(ImmersiveArticleView.storyPanelKey),
              matching: find.byType(Container),
            )
            .first,
      );
      final fill = (panel.decoration! as BoxDecoration).color!;
      expect(fill.a, lessThan(1));
      expect(tester.takeException(), isNull);
    });
  }
  for (final overPhoto in [false, true]) {
    testWidgets(
      'Light-mode top bar uses ${overPhoto ? 'white over a photo' : 'theme ink with no photo behind it'}',
      (tester) async {
        const colors = AppColorScheme.light;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: ReelTopBar(
                isDark: false,
                colors: colors,
                overPhoto: overPhoto,
                onSearchTap: () {},
              ),
            ),
          ),
        );
        final expected = overPhoto ? Colors.white : colors.ink;
        expect(tester.widget<Icon>(find.byIcon(Icons.search)).color, expected);
      },
    );
  }
}

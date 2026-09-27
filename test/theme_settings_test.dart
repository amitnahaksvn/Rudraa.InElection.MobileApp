import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_election/features/onboarding/presentation/pages/welcome_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    show NewsArticle;
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';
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
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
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
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColorScheme.light.bg,
      );
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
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
      await tester.pageBack();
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

      await tester.pageBack();
      await tester.pumpAndSettle();
      final feed = find.descendant(
        of: find.byType(NewsFeedPage),
        matching: find.byType(Scaffold),
      );
      expect(
        tester.widget<Scaffold>(feed).backgroundColor,
        AppColorScheme.light.bg,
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
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
        AppColorScheme.light.bg,
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
        AppColorScheme.dark.bg,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester.widget<ReelBottomNav>(find.byType(ReelBottomNav)).colors,
        AppColorScheme.dark,
      );
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'Reader and source panel respect ${dark ? 'dark' : 'light'} mode',
      (tester) async {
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
        final context = tester.element(find.byType(ImmersiveArticleView));
        showEventSources(context, _article);
        await tester.pumpAndSettle();
        final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(
          sheet.backgroundColor,
          dark ? const Color(0xFF101D1E) : colors.surface,
        );
        final sourceHeading = tester.widget<Text>(
          find.text('Reported by 1 source'),
        );
        expect(sourceHeading.style?.color, colors.inkSoft);
        expect(tester.takeException(), isNull);
      },
    );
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
                activeTab: 0,
                onTabChanged: (_) {},
                onSearchTap: () {},
              ),
            ),
          ),
        );
        final expected = overPhoto ? Colors.white : colors.ink;
        expect(
          tester.widget<Text>(find.text('For you')).style?.color,
          expected,
        );
        expect(tester.widget<Icon>(find.byIcon(Icons.search)).color, expected);
      },
    );
  }
}

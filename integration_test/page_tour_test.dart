// Walks every screen a reader can reach against the live API, in one language,
// theme and text size, and reports each layout error (overflows above all) and
// each step it could not do:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/page_tour_test.dart \
//     --dart-define=LANG=te [--dart-define=THEME=light] \
//     [--dart-define=SCALE=1.3] [--dart-define=FEED=12] -d <device>
//
// Errors print as `LAYOUT <screen>: …`, steps that could not run as
// `SKIPPED <step>: …`, and the run ends with `TOUR RESULT <lang>: n layout
// problem(s), m skipped`. Screenshots land in
// build/screenshots/<DEVICE>_<LANG>_<screen>.png.
//
// Not reached, because the app switches them off: search, the manifesto
// tracker, donors and schemes. Not reached, because they need an account:
// saved, liked and disliked lists, and the profile editor; the sign-in page is.
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_bottom_nav.dart';

const _device = String.fromEnvironment('DEVICE', defaultValue: 'device');
const _lang = String.fromEnvironment('LANG', defaultValue: 'en');
const _theme = String.fromEnvironment('THEME', defaultValue: 'dark');
const _scale = String.fromEnvironment('SCALE', defaultValue: '1.0');
const _feedStories = int.fromEnvironment('FEED', defaultValue: 12);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var screen = 'start';
  final problems = <String, Set<String>>{};
  final skipped = <String>[];

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    screen = name;
    await wait(tester, 2);
    await binding.takeScreenshot('${_device}_${_lang}_$name');
  }

  Future<bool> until(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) return true;
    }
    return false;
  }

  Future<void> step(String name, Future<void> Function() body) async {
    screen = name;
    try {
      await body();
      debugPrint('TOUR: $name done');
    } catch (e) {
      final why = e.toString().split('\n').first;
      skipped.add('$name: $why');
      debugPrint('SKIPPED $name: $why');
    }
  }

  Size size(WidgetTester tester) =>
      tester.view.physicalSize / tester.view.devicePixelRatio;

  Future<void> back(WidgetTester tester) async {
    final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
    await nav.maybePop();
    await wait(tester, 2);
  }

  Future<void> scrollDown(WidgetTester tester) async {
    final s = size(tester);
    await tester.flingFrom(
      Offset(s.width / 2, s.height * 0.7),
      Offset(0, -s.height * 0.5),
      1200,
    );
    await wait(tester, 2);
  }

  /// Taps the bottom menu's item at [fraction] of its width.
  Future<void> navTab(WidgetTester tester, double fraction) async {
    final bar = tester.getRect(find.byType(ReelBottomNav));
    await tester.tapAt(
      Offset(bar.left + bar.width * fraction, bar.bottom - 38),
    );
    await wait(tester, 6);
  }

  Future<void> scrollToTop(WidgetTester tester) async {
    final s = size(tester);
    for (var i = 0; i < 2; i++) {
      await tester.flingFrom(
        Offset(s.width / 2, s.height * 0.3),
        Offset(0, s.height * 0.6),
        2500,
      );
      await wait(tester, 1);
    }
  }

  /// Scrolls until [finder] can be tapped, then taps it.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    final target = finder.hitTestable();
    for (var i = 0; i < 10 && target.evaluate().isEmpty; i++) {
      final s = size(tester);
      await tester.dragFrom(
        Offset(s.width / 2, s.height * 0.6),
        Offset(0, -s.height * 0.25),
      );
      await wait(tester, 1);
    }
    await tester.tap(target.first);
  }

  testWidgets('page tour in $_lang', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setBool('alerts_prompt_offered', true);
    await prefs.setString('theme_mode', _theme);
    await prefs.setString('app_language', _lang);
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await initializeDateFormatting();
    Intl.defaultLocale = OnboardingStorage.languageCode;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    final scale = double.parse(_scale);
    if (scale != 1) tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final reportError = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString().split('\n').first;
      if (problems.putIfAbsent(screen, () => {}).add(text)) {
        debugPrint('LAYOUT $screen: $text');
      }
    };
    addTearDown(() => FlutterError.onError = reportError);

    // Android draws to a surface a screenshot cannot read until it is converted.
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(const InElectionApp());
    await wait(tester, 1);
    debugPrint(
      'TOUR: $_lang $_theme x$_scale on ${size(tester)} '
      '(language in use: ${OnboardingStorage.languageCode})',
    );

    await step('feed', () async {
      await until(tester, find.byType(ImmersiveArticleView));
      await wait(tester, 4);
      for (var i = 0; i < _feedStories; i++) {
        await shot(tester, 'feed_$i');
        final s = size(tester);
        await tester.flingFrom(
          Offset(s.width / 2, s.height / 2),
          const Offset(0, -420),
          1400,
        );
        await wait(tester, 3);
      }
    });

    Future<void> openFirstOverviewLine(String name) async {
      final prefix = trf('Open story: {story}', {'story': ''});
      final line = find.bySemanticsLabel(RegExp('^${RegExp.escape(prefix)}'));
      if (!await until(tester, line, timeout: const Duration(seconds: 8))) {
        throw 'no tappable overview line';
      }
      await tester.tap(line.first);
      await wait(tester, 6);
      await shot(tester, name);
      await back(tester);
    }

    await step('summary_day', () async {
      // The summary button, which rides on the menu's top edge.
      final bar = tester.getRect(find.byType(ReelBottomNav));
      await tester.tapAt(Offset(bar.center.dx, bar.top + 8));
      await wait(tester, 15);
      await shot(tester, 'summary_day');
      await openFirstOverviewLine('summary_day_story');
      await scrollDown(tester);
      await shot(tester, 'summary_day_scrolled');
    });

    await step('summary_week', () async {
      await tester.tap(find.text(tr('Weekly')).hitTestable().first);
      await wait(tester, 12);
      await shot(tester, 'summary_week');
      await openFirstOverviewLine('summary_week_story');
      await scrollDown(tester);
      await shot(tester, 'summary_week_scrolled');
    });

    await step('leave_summary', () async {
      await back(tester);
      await wait(tester, 3);
    });

    await step('explore', () async {
      await navTab(tester, 0.305);
      await shot(tester, 'explore');
      await scrollDown(tester);
      await shot(tester, 'explore_scrolled');
    });

    Future<void> exploreTile(
      String title,
      String name, {
      Future<void> Function()? inside,
    }) => step(name, () async {
      await reveal(tester, find.text(tr(title)));
      await wait(tester, 10);
      await shot(tester, name);
      if (inside != null) await inside();
      await scrollDown(tester);
      await shot(tester, '${name}_scrolled');
      await back(tester);
    });

    await exploreTile('India General Elections', 'elections');
    await exploreTile(
      'Political Parties',
      'parties',
      inside: () async {
        final first = find.textContaining('Bharatiya Janata Party');
        if (await until(tester, first, timeout: const Duration(seconds: 10))) {
          await tester.tap(first.first);
          await wait(tester, 10);
          await shot(tester, 'party_detail');
          await scrollDown(tester);
          await shot(tester, 'party_detail_scrolled');
          await back(tester);
        } else {
          throw 'no party to open';
        }
        screen = 'parties';
      },
    );
    await exploreTile(
      'Candidates',
      'candidates',
      inside: () async {
        final s = size(tester);
        await tester.tapAt(Offset(s.width / 2, s.height * 0.4));
        await wait(tester, 10);
        await shot(tester, 'candidate_detail');
        await scrollDown(tester);
        await shot(tester, 'candidate_detail_scrolled');
        await back(tester);
        screen = 'candidates';
      },
    );

    await step('map', () async {
      await navTab(tester, 0.693);
      await wait(tester, 6);
      await shot(tester, 'map');
      final s = size(tester);
      await tester.tapAt(Offset(s.width * 0.5, s.height * 0.35));
      await wait(tester, 3);
      await shot(tester, 'map_state');
    });

    await step('you', () async {
      await navTab(tester, 0.888);
      await shot(tester, 'you');
      await scrollDown(tester);
      await shot(tester, 'you_scrolled');
    });

    final l = AppLocalizations.of(tester.element(find.byType(ReelBottomNav)));
    Future<void> youRow(String name, String label) => step(name, () async {
      await scrollToTop(tester);
      await reveal(tester, find.text(label));
      await wait(tester, 4);
      await shot(tester, name);
      await scrollDown(tester);
      await shot(tester, '${name}_scrolled');
      await back(tester);
      screen = 'you';
    });

    await youRow('followed_stories', tr('Followed stories'));
    await youRow('language_sheet', l.t('settings.language'));
    await youRow('screen_mode_sheet', tr('Screen mode'));
    await youRow('feedback', tr('Feedback & contact'));
    await youRow('terms', l.t('settings.terms'));
    await youRow('sign_in', tr('Sign in'));

    debugPrint('TOUR: finished on ${size(tester)}');
    for (final entry in problems.entries) {
      for (final p in entry.value) {
        debugPrint('SUMMARY $_device $_lang ${entry.key}: $p');
      }
    }
    debugPrint(
      'TOUR RESULT $_device $_lang $_theme x$_scale: '
      '${problems.values.fold(0, (n, s) => n + s.length)} layout problem(s), '
      '${skipped.length} skipped',
    );
  });
}

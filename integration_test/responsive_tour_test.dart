// Walks the main screens against the live API and screenshots each, so the
// layout can be checked on phones and tablets of different sizes:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/responsive_tour_test.dart \
//     --dart-define=DEVICE=se [--dart-define=THEME=light] -d <device>
//
// Screenshots land in build/screenshots/<DEVICE>_<screen>.png. Layout errors
// (overflows above all) are collected per screen and printed as
// `LAYOUT <screen>: …` rather than failing the run, so one run reports them all.
import 'dart:io' show Platform;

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

const _device = String.fromEnvironment('DEVICE', defaultValue: 'device');
const _theme = String.fromEnvironment('THEME', defaultValue: 'dark');

/// How many feed stories to screenshot, and whether to stop after the feed.
const _feedStories = int.fromEnvironment('FEED', defaultValue: 3);
const _feedOnly = bool.fromEnvironment('FEED_ONLY');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var screen = 'start';
  final problems = <String, Set<String>>{};

  Future<void> shot(WidgetTester tester, String name) async {
    screen = name;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot('${_device}_$name');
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
    debugPrint('TOUR: timed out waiting for $finder');
    return false;
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> step(String name, Future<void> Function() body) async {
    screen = name;
    try {
      await body();
      debugPrint('TOUR: $name done');
    } catch (e) {
      debugPrint('TOUR: $name skipped: $e');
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

  Future<void> navTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await wait(tester, 6);
  }

  /// Opens the Explore tile titled [title], screenshots it top and scrolled,
  /// then comes back.
  Future<void> exploreTile(
    WidgetTester tester,
    String title,
    String name, {
    Future<void> Function()? inside,
  }) async {
    await step(name, () async {
      final tile = find.text(title).hitTestable();
      for (var i = 0; i < 8 && tile.evaluate().isEmpty; i++) {
        final s = size(tester);
        await tester.dragFrom(
          Offset(s.width / 2, s.height * 0.6),
          Offset(0, -s.height * 0.25),
        );
        await wait(tester, 1);
      }
      await tester.tap(tile.first);
      await wait(tester, 10);
      await shot(tester, name);
      if (inside != null) await inside();
      await scrollDown(tester);
      await shot(tester, '${name}_scrolled');
      await back(tester);
    });
  }

  testWidgets('responsive tour', (tester) async {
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

    final reportError = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString().split('\n').first;
      if (problems.putIfAbsent(screen, () => {}).add(text)) {
        debugPrint('LAYOUT $screen: $text');
      }
    };
    addTearDown(() => FlutterError.onError = reportError);

    await tester.pumpWidget(const InElectionApp());
    await wait(tester, 1);
    // Android draws to a surface a screenshot can't read until it is converted.
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
    debugPrint('TOUR: screen ${size(tester)}');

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

    if (_feedOnly) return;

    await step('summary', () async {
      await tester.tap(
        find.bySemanticsLabel('Today in politics').hitTestable().first,
      );
      await wait(tester, 15);
      await shot(tester, 'summary_day');
      await scrollDown(tester);
      await shot(tester, 'summary_day_scrolled');
      await back(tester);
    });

    await step('explore', () async {
      await navTab(tester, 'Elections');
      await shot(tester, 'explore');
      await scrollDown(tester);
      await shot(tester, 'explore_scrolled');
      await tester.flingFrom(
        Offset(size(tester).width / 2, size(tester).height * 0.3),
        Offset(0, size(tester).height),
        1500,
      );
      await wait(tester, 2);
    });

    await exploreTile(tester, 'India General Elections', 'elections');
    await exploreTile(
      tester,
      'Political Parties',
      'parties',
      inside: () async {
        await step('party_detail', () async {
          final first = find.textContaining('Bharatiya Janata Party');
          if (await until(
            tester,
            first,
            timeout: const Duration(seconds: 10),
          )) {
            await tester.tap(first.first);
            await wait(tester, 10);
            await shot(tester, 'party_detail');
            await scrollDown(tester);
            await shot(tester, 'party_detail_scrolled');
            await back(tester);
          }
          screen = 'parties';
        });
      },
    );
    await exploreTile(tester, 'Candidates', 'candidates');

    await step('map', () async {
      await navTab(tester, 'Elections');
      await tester.tap(find.text('Election map'));
      await wait(tester, 6);
      await shot(tester, 'map');
    });

    await step('you', () async {
      await navTab(tester, 'You');
      await shot(tester, 'you');
      await scrollDown(tester);
      await shot(tester, 'you_scrolled');
    });

    debugPrint('TOUR: finished on ${size(tester)}');
    for (final entry in problems.entries) {
      for (final p in entry.value) {
        debugPrint('SUMMARY ${entry.key}: $p');
      }
    }
    debugPrint(
      'TOUR: ${problems.values.fold(0, (n, s) => n + s.length)} layout problem(s)',
    );
  });
}

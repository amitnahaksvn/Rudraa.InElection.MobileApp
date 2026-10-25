// Walks the screens added with the language, comments and feed-tab work, in
// one language, and screenshots each, so layout and truncation can be checked
// on phones and tablets of different sizes:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/feature_tour_test.dart \
//     --dart-define=DEVICE=se --dart-define=LANG=hi \
//     [--dart-define=COMMENTS_ARTICLE=<feed article id with comments>] -d <device>
//
// Screenshots land in build/screenshots/<DEVICE>_<LANG>_<screen>.png. Layout
// errors (overflows above all) are printed as `LAYOUT <screen>: …` and
// summarised at the end, rather than failing the run.
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/update/app_update.dart';
import 'package:in_election/features/candidates/presentation/pages/candidate_detail_page.dart';
import 'package:in_election/features/candidates/presentation/pages/person_profile_page.dart';
import 'package:in_election/features/comments/presentation/comments_sheet.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/onboarding/presentation/pages/onboarding_flow.dart';
import 'package:in_election/features/parties/data/repositories/party_repository.dart';
import 'package:in_election/features/parties/presentation/pages/party_detail_page.dart';
import 'package:in_election/features/parties/presentation/pages/party_list_page.dart';

const _device = String.fromEnvironment('DEVICE', defaultValue: 'device');
const _lang = String.fromEnvironment('LANG', defaultValue: 'en');
const _theme = String.fromEnvironment('THEME', defaultValue: 'light');
const _commentsArticle = String.fromEnvironment(
  'COMMENTS_ARTICLE',
  defaultValue: '6ad8f9964a2875ae2dfa5a39',
);
const _candidateId = int.fromEnvironment('CANDIDATE', defaultValue: 39577);
const _personId = int.fromEnvironment('PERSON', defaultValue: 115);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var screen = 'start';
  final problems = <String, Set<String>>{};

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
    debugPrint('TOUR: timed out waiting for $finder');
    return false;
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

  NavigatorState nav() => InElectionApp.navigatorKey.currentState!;

  Future<void> back(WidgetTester tester) async {
    await nav().maybePop();
    await wait(tester, 2);
  }

  Future<void> scrollDown(WidgetTester tester, {double by = 0.5}) async {
    final s = size(tester);
    await tester.flingFrom(
      Offset(s.width / 2, s.height * 0.7),
      Offset(0, -s.height * by),
      1200,
    );
    await wait(tester, 2);
  }

  /// Opens [page], screenshots it, and two screens further down.
  Future<void> page(WidgetTester tester, String name, Widget page, {int scrolls = 2}) async {
    await step(name, () async {
      nav().push(MaterialPageRoute<void>(builder: (_) => page));
      await wait(tester, 12);
      await shot(tester, name);
      for (var i = 1; i <= scrolls; i++) {
        await scrollDown(tester, by: 0.6);
        await shot(tester, '${name}_$i');
      }
      await back(tester);
    });
  }

  testWidgets('feature tour', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    await prefs.setString('theme_mode', _theme);
    await prefs.setString('app_language', _lang);
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    AppLocalizations.current = AppLocalizations(Locale(_lang));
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
    debugPrint('TOUR: screen ${size(tester)} in $_lang');

    await step('feed', () async {
      await until(tester, find.byType(ImmersiveArticleView));
      await wait(tester, 4);
      await shot(tester, 'feed_foryou');
    });

    for (final tab in [FeedTab.critical, FeedTab.goodNews, FeedTab.following]) {
      await step('tab_${tab.name}', () async {
        await tester.tap(find.byKey(ValueKey('feedTab-${tab.name}')));
        await wait(tester, 2);
        if (tab != FeedTab.following) {
          await until(tester, find.byType(ImmersiveArticleView));
        }
        await wait(tester, 4);
        await shot(tester, 'feed_${tab.name}');
      });
    }
    await step('tab_back', () async {
      await tester.tap(find.byKey(const ValueKey('feedTab-forYou')));
      await wait(tester, 6);
    });

    await step('comments', () async {
      final context = InElectionApp.navigatorKey.currentContext!;
      // Reading is open to guests; only writing needs an account.
      showCommentsSheet(context, _commentsArticle);
      await wait(tester, 8);
      await shot(tester, 'comments');
      final translate = find.text(tr('Translate'));
      if (await until(tester, translate, timeout: const Duration(seconds: 5))) {
        await tester.tap(translate.first);
        await wait(tester, 6);
        await shot(tester, 'comments_translated');
      }
      await back(tester);
    });

    await page(tester, 'parties', const PartyListPage());
    await step('party_detail', () async {
      final party = await PartyRepository(const ApiClient()).getParty('BJP');
      nav().push(
        MaterialPageRoute<void>(builder: (_) => PartyDetailPage(party: party)),
      );
      await wait(tester, 12);
      await shot(tester, 'party_detail');
      for (var i = 1; i <= 3; i++) {
        await scrollDown(tester, by: 0.6);
        await shot(tester, 'party_detail_$i');
      }
      await back(tester);
    });
    await page(
      tester,
      'candidate_detail',
      const CandidateDetailPage(candidateId: _candidateId),
      scrolls: 3,
    );
    await page(tester, 'person_profile', const PersonProfilePage(personId: _personId));

    await step('update', () async {
      final context = InElectionApp.navigatorKey.currentContext!;
      AppUpdateSheet.show(
        context,
        const AppUpdateInfo(latestVersion: '1.0.30', updateAvailable: true),
      );
      await wait(tester, 2);
      await shot(tester, 'update_available');
      await back(tester);
      AppUpdateSheet.show(
        context,
        const AppUpdateInfo(
          latestVersion: '1.0.30',
          updateAvailable: true,
          updateRequired: true,
        ),
      );
      await wait(tester, 2);
      await shot(tester, 'update_required');
      // A required update can't be dismissed: leave by replacing the route.
      nav().popUntil((route) => route.isFirst);
      await wait(tester, 1);
    });

    await step('onboarding', () async {
      nav().push(
        MaterialPageRoute<void>(
          builder: (_) => const OnboardingFlow(includeIntro: false),
        ),
      );
      await wait(tester, 3);
      await shot(tester, 'onboarding_language');
      await tester.tap(find.byKey(OnboardingFlow.continueKey));
      await wait(tester, 3);
      await shot(tester, 'onboarding_alerts');
      nav().popUntil((route) => route.isFirst);
      await wait(tester, 1);
    });

    await step('you', () async {
      await tester.tap(find.text(tr('nav.you')).last);
      await wait(tester, 5);
      await shot(tester, 'you');
      await scrollDown(tester);
      await shot(tester, 'you_1');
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

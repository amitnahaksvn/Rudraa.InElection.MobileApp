import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/region/region.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/onboarding/presentation/pages/onboarding_flow.dart';
import 'package:in_election/features/onboarding/presentation/pages/welcome_page.dart';

Future<void> _start(WidgetTester tester, Map<String, Object> prefs) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  GoogleFonts.config.allowRuntimeFetching = false;
  await TokenStorage.init();
  await OnboardingStorage.init();
  await ThemeStorage.init();
  AppLocalizations.current = AppLocalizations(
    Locale(OnboardingStorage.languageCode),
  );
  await tester.pumpWidget(const InElectionApp());
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Region', () {
    test('topic keys match the API', () {
      expect(Region.topicKey(const Duration(hours: 5, minutes: 30)), 'p0530');
      expect(Region.topicKey(const Duration(hours: -3, minutes: -30)), 'm0330');
      expect(Region.topicKey(Duration.zero), 'p0000');
      expect(Region.topicKey(const Duration(hours: 13, minutes: 45)), 'p1345');
    });

    test('offsets are labelled as GMT', () {
      expect(
        Region.offsetLabel(const Duration(hours: 5, minutes: 30)),
        'GMT+5:30',
      );
      expect(Region.offsetLabel(const Duration(hours: -5)), 'GMT−5');
    });

    test('high-priority alerts join the topic of the phone’s own clock, and a '
        'zone chosen in an earlier version is dropped', () async {
      SharedPreferences.setMockInitialValues({
        'app_country': 'US',
        'app_time_zone': 'America/New_York',
      });
      await OnboardingStorage.init();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_time_zone'), isNull);
      final device = Region.topicKey(DateTime.now().timeZoneOffset);
      expect(
        PushNotifications.topicName(AlertTopic.highPriority),
        'high-priority-news-$device',
      );
      expect(
        PushNotifications.topicName(AlertTopic.summaries),
        'news-summaries',
      );
    });
  });

  testWidgets('A first run asks language, shows the intro, then alerts, and '
      'lands on the feed; the time zone is the device’s', (tester) async {
    await _start(tester, {});
    expect(find.text('Step 1 of 2'), findsOneWidget);

    // Picking Hindi switches the app at once.
    await _tap(tester, find.byKey(const ValueKey('language:hi')));
    expect(find.text('अपनी भाषा चुनें'), findsOneWidget);
    await _tap(tester, find.byKey(OnboardingFlow.continueKey));
    expect(OnboardingStorage.languageCode, 'hi');

    // The intro: its Skip moves on rather than ending onboarding.
    expect(find.byType(WelcomePage), findsOneWidget);
    await _tap(tester, find.text('छोड़ें'));

    // No country or time zone step: alerts follow the device's clock.
    expect(find.text('आप कहाँ से पढ़ रहे हैं?'), findsNothing);
    expect(find.text('चरण 2 / 2'), findsOneWidget);
    // No Firebase in tests: the alerts step says so and just moves on.
    expect(find.text('कोई ज़रूरी ख़बर न छूटे।'), findsOneWidget);
    await _tap(tester, find.byKey(OnboardingFlow.continueKey));

    expect(find.byType(NewsFeedPage), findsOneWidget);
    expect(OnboardingStorage.onboardingComplete, isTrue);
    expect(OnboardingStorage.preferencesOffered, isTrue);
    expect(Region.alertOffset(), DateTime.now().timeZoneOffset);
    // The alerts step was the offer, so the separate prompt stays away.
    expect(await NotificationStorage.offered(), isTrue);
  });

  testWidgets('A first run offers every language at once, before the API has '
      'answered', (tester) async {
    // Nothing cached and nothing fetched: only what the app ships.
    await _start(tester, {});
    for (final code in ['en', 'hi', 'te', 'or', 'kn', 'ta', 'bn']) {
      expect(
        find.byKey(ValueKey('language:$code')),
        findsOneWidget,
        reason: code,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Every step can be skipped, leaving the defaults', (
    tester,
  ) async {
    await _start(tester, {});
    await _tap(tester, find.byKey(OnboardingFlow.skipKey)); // language
    await _tap(tester, find.text('Skip')); // intro
    await _tap(tester, find.byKey(OnboardingFlow.skipKey)); // alerts
    expect(find.byType(NewsFeedPage), findsOneWidget);
    expect(OnboardingStorage.languageChosen, isFalse);
    expect(OnboardingStorage.languageCode, 'en');
    expect(OnboardingStorage.onboardingComplete, isTrue);
  });

  testWidgets('A reader onboarded before is asked the preferences once, '
      'without the intro', (tester) async {
    await _start(tester, {'onboarding_complete': true});
    expect(find.byType(OnboardingFlow), findsOneWidget);
    expect(find.text('Step 1 of 2'), findsOneWidget);
    await _tap(tester, find.byKey(OnboardingFlow.continueKey));
    // Straight to the alerts: no slides.
    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('Never miss what matters.'), findsOneWidget);
    await _tap(tester, find.byKey(OnboardingFlow.skipKey));
    expect(find.byType(NewsFeedPage), findsOneWidget);

    // And not again.
    await OnboardingStorage.init();
    expect(OnboardingStorage.onboardingComplete, isTrue);
  });

  for (final code in ['en', 'hi', 'te', 'or']) {
    testWidgets('Every step fits an iPhone SE in $code', (tester) async {
      await _start(tester, {'app_language': code});
      tester.view.physicalSize = const Size(375, 667);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byKey(OnboardingFlow.continueKey));
      // Every slide of the intro.
      for (var i = 0; i < 2; i++) {
        expect(tester.takeException(), isNull, reason: 'slide $i');
        await _tap(tester, find.byType(FilledButton).last);
      }
      expect(find.text(tr('Never miss what matters.')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byKey(OnboardingFlow.continueKey));
      expect(tester.takeException(), isNull);
    });
  }
}

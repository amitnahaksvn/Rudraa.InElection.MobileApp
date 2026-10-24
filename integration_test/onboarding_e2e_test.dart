// A first run on a device: language, intro, country and time zone, alerts,
// then the feed and Settings, with real Firebase:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/onboarding_e2e_test.dart -d <device>
//
// Screenshots land in build/screenshots/onboarding_<step>.png. When
// notifications are already allowed for the app, the alerts step turns them
// on and the test checks the topics joined; otherwise it says so and skips.
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/onboarding/presentation/pages/onboarding_flow.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder, [int tenths = 10]) async {
    await tester.ensureVisible(finder.first);
    await wait(tester, 3);
    await tester.tap(finder.first);
    await wait(tester, tenths);
  }

  testWidgets('first run: preferences, then the feed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('theme_mode', 'dark');
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await initializeDateFormatting();
    await PushNotifications.init();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    final status = PushNotifications.isReady
        ? (await FirebaseMessaging.instance.getNotificationSettings())
              .authorizationStatus
        : null;
    debugPrint('ONB firebase ready: ${PushNotifications.isReady}, '
        'permission: $status');

    await tester.pumpWidget(const InElectionApp());
    await wait(tester, 20);
    await binding.takeScreenshot('onboarding_1_language');

    // Telugu, live.
    await tap(tester, find.byKey(const ValueKey('language:te')));
    expect(find.text('మీ భాషను ఎంచుకోండి'), findsOneWidget);
    await binding.takeScreenshot('onboarding_1_language_te');
    await tap(tester, find.byKey(OnboardingFlow.continueKey));

    // The three slides.
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.byType(FilledButton).last, 8);
    }
    expect(find.text('మీరు ఎక్కడి నుంచి చదువుతున్నారు?'), findsOneWidget);
    await binding.takeScreenshot('onboarding_2_region_default');

    // Country: search and pick India; its one zone is chosen.
    await tap(tester, find.byKey(const ValueKey('regionCountry')));
    await tester.enterText(find.byType(TextField), 'India');
    await wait(tester, 8);
    await tap(tester, find.byKey(const ValueKey('country:IN')));
    expect(find.byKey(const ValueKey('zone:Asia/Kolkata')), findsOneWidget);
    expect(find.text('GMT+5:30'), findsOneWidget);
    await binding.takeScreenshot('onboarding_2_region_india');
    await tap(tester, find.byKey(OnboardingFlow.continueKey));
    expect(OnboardingStorage.countryCode, 'IN');
    expect(OnboardingStorage.timeZone, 'Asia/Kolkata');

    await binding.takeScreenshot('onboarding_3_alerts');
    // Undetermined, iOS asks: someone (or a script) answers the system
    // prompt while the test waits for the topics to be joined.
    final askable = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional ||
        (status == AuthorizationStatus.notDetermined &&
            const bool.fromEnvironment('ANSWER_PROMPT'));
    if (askable) {
      await tap(tester, find.byKey(OnboardingFlow.continueKey), 20);
      debugPrint('ONB awaiting permission');
      for (var i = 0;
          i < 120 && await NotificationStorage.joinedName(AlertTopic.summaries) == null &&
              !await NotificationStorage.joined(AlertTopic.summaries);
          i++) {
        await wait(tester, 5);
      }
      await wait(tester, 20);
      final news = await NotificationStorage.joinedName(AlertTopic.highPriority);
      debugPrint('ONB joined news topic: $news, summaries: '
          '${await NotificationStorage.joined(AlertTopic.summaries)}');
      expect(news, 'high-priority-news-p0530');
      expect(await NotificationStorage.joined(AlertTopic.summaries), isTrue);
    } else {
      debugPrint('ONB notifications not allowed on this device: '
          'skipping the alerts step');
      await tap(tester, find.byKey(OnboardingFlow.skipKey));
    }

    for (var i = 0; i < 100 && find.byType(NewsFeedPage).evaluate().isEmpty; i++) {
      await wait(tester, 1);
    }
    expect(find.byType(NewsFeedPage), findsOneWidget);
    expect(OnboardingStorage.onboardingComplete, isTrue);
    await wait(tester, 40);
    await binding.takeScreenshot('onboarding_4_feed');

    // Settings shows the choice, in Telugu.
    await tap(tester, find.text('మీరు').last, 20);
    final region = find.textContaining('GMT+5:30');
    await tester.ensureVisible(region.first);
    await wait(tester, 5);
    expect(region, findsOneWidget);
    await binding.takeScreenshot('onboarding_5_settings');
    expect(tester.takeException(), isNull);
  });
}

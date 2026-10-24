// Follows a live story from the feed's bell and checks the device joined its
// alerts topic, with real Firebase:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/follow_story_e2e_test.dart -d <device>
//
// Prints `FOLLOW topic: story-<incidentId>` for a test push to that topic.
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('follow a story from the feed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('preferences_offered', true);
    // The one-time alerts sheet would cover the feed.
    await prefs.setBool('alerts_prompt_offered', true);
    await prefs.setString('theme_mode', 'dark');
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await initializeDateFormatting();
    await PushNotifications.init();
    await StoryFollows.init();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    debugPrint('FOLLOW permission: ${(await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus}');

    await tester.pumpWidget(const InElectionApp());
    for (var i = 0; i < 300 && find.byType(ImmersiveArticleView).evaluate().isEmpty; i++) {
      await wait(tester, 1);
    }
    await wait(tester, 30);

    // Swipe to the first story with a chronology (its row says "Story so far"),
    // open it, and follow the story from the sheet's header.
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final storyRow = find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').startsWith('Story so far'),
    );
    for (var i = 0; i < 25 && storyRow.hitTestable().evaluate().isEmpty; i++) {
      await tester.flingFrom(Offset(size.width / 2, size.height / 2), const Offset(0, -420), 1400);
      await wait(tester, 25);
    }
    await tester.tap(storyRow.hitTestable().first);
    await wait(tester, 40);
    debugPrint('FOLLOW tapping the sheet\'s bell');
    await tester.tap(find.byKey(FollowStoryButton.buttonKey));
    // Long enough for someone to answer the permission prompt, if it shows.
    await wait(tester, 150);
    await binding.takeScreenshot('follow_1_feed_following');

    final followed = StoryFollows.follows.value.values.single;
    debugPrint('FOLLOW story: ${followed.name}');
    debugPrint('FOLLOW topic: ${StoryFollows.topicOf(followed.incidentId)}');
    expect(StoryFollows.isFollowing(followed.incidentId), isTrue);
    // Joining again succeeds only when Firebase accepts the topic.
    expect(await PushNotifications.joinTopic(StoryFollows.topicOf(followed.incidentId)), isTrue);

    // The sheet's bell says Following.
    expect(find.byTooltip('Unfollow this story'), findsOneWidget);
    await binding.takeScreenshot('follow_2_sheet');
    expect(tester.takeException(), isNull);
  });
}

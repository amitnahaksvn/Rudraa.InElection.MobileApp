import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';

const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  setUp(() {
    for (final topic in AlertTopic.values) {
      PushNotifications.statusOf(topic).value = PushStatus.unavailable;
    }
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_messaging, null);
  });

  test('a stalled news subscribe still settles the summaries switch', () async {
    SharedPreferences.setMockInitialValues({
      AlertTopic.highPriority.enabledKey: true,
      AlertTopic.summaries.enabledKey: true,
    });
    final stalled = Completer<Map<String, Object?>>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_messaging, (call) {
          switch (call.method) {
            case 'Messaging#getNotificationSettings':
              return Future.value(<String, int>{'authorizationStatus': 1});
            case 'Messaging#subscribeToTopic':
              final topic = (call.arguments as Map)['topic'];
              // The news topic is per time zone: high-priority-news-p0530.
              return (topic as String).startsWith(AlertTopic.highPriority.topic)
                  ? stalled.future
                  : Future.value(<String, Object?>{});
          }
          return Future.value();
        });

    unawaited(PushNotifications.debugSyncAll());
    await pumpEventQueue();

    for (final topic in AlertTopic.values) {
      expect(PushNotifications.statusOf(topic).value, PushStatus.on);
    }
    expect(await NotificationStorage.joined(AlertTopic.summaries), isTrue);
    expect(await NotificationStorage.joined(AlertTopic.highPriority), isFalse);
    stalled.complete({});
  });

  /// Records every topic call, answering each at once.
  List<String> recordCalls() {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_messaging, (call) {
          switch (call.method) {
            case 'Messaging#getNotificationSettings':
              return Future.value(<String, int>{'authorizationStatus': 1});
            case 'Messaging#subscribeToTopic':
              calls.add('+${(call.arguments as Map)['topic']}');
              return Future.value(<String, Object?>{});
            case 'Messaging#unsubscribeFromTopic':
              calls.add('-${(call.arguments as Map)['topic']}');
              return Future.value(<String, Object?>{});
          }
          return Future.value();
        });
    return calls;
  }

  test('an English reader leaves a Telugu topic a timed-out subscribe left '
      'behind', () async {
    final english = PushNotifications.topicName(
      AlertTopic.summaries,
      language: kDefaultLanguage,
    );
    SharedPreferences.setMockInitialValues({
      AlertTopic.summaries.enabledKey: true,
      AlertTopic.summaries.joinedKey: true,
      '${AlertTopic.summaries.joinedKey}_name': english,
      // The Telugu subscribe gave up on here, but sent by the SDK anyway.
      '${AlertTopic.summaries.joinedKey}_names': ['$english-te', english],
      '${AlertTopic.summaries.joinedKey}_languages_swept': true,
    });
    await OnboardingStorage.init();
    final calls = recordCalls();

    await PushNotifications.debugSyncAll();

    expect(calls, contains('-$english-te'));
    expect(calls, contains('+$english'));
    expect(calls, isNot(contains('-$english')));
    expect(await NotificationStorage.maybeJoined(AlertTopic.summaries), {
      english,
    });
  });

  test('once per install, every other language\'s topic is left', () async {
    SharedPreferences.setMockInitialValues({
      AlertTopic.summaries.enabledKey: true,
      AlertTopic.summaries.joinedKey: true,
      '${AlertTopic.summaries.joinedKey}_name': 'news-summaries',
    });
    await OnboardingStorage.init();
    final calls = recordCalls();

    await PushNotifications.debugSyncAll();

    for (final code in ['hi', 'te', 'or']) {
      expect(calls, contains('-news-summaries-$code'));
    }
    expect(calls, isNot(contains('-news-summaries')));
    expect(calls.last, '+news-summaries');
    expect(
      await NotificationStorage.languagesSwept(AlertTopic.summaries),
      isTrue,
    );

    calls.clear();
    await PushNotifications.debugSyncAll();
    expect(calls, ['+news-summaries']);
  });

  test('turning alerts off leaves every topic the install may be on', () async {
    SharedPreferences.setMockInitialValues({
      AlertTopic.summaries.enabledKey: false,
      AlertTopic.summaries.joinedKey: true,
      '${AlertTopic.summaries.joinedKey}_name': 'news-summaries',
      '${AlertTopic.summaries.joinedKey}_names': [
        'news-summaries',
        'news-summaries-te',
      ],
    });
    final calls = recordCalls();

    await PushNotifications.debugSyncAll();

    expect(
      calls.toSet(),
      containsAll({'-news-summaries', '-news-summaries-te'}),
    );
    expect(calls.where((c) => c.startsWith('+summ')), isEmpty);
    expect(await NotificationStorage.joined(AlertTopic.summaries), isFalse);
    expect(
      await NotificationStorage.maybeJoined(AlertTopic.summaries),
      isEmpty,
    );
  });
}

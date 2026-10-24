import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/notification_storage.dart';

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
              return (topic as String).startsWith(
                    AlertTopic.highPriority.topic,
                  )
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
}

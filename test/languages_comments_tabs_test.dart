import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/localization/names.dart';
import 'package:in_election/core/localization/remote_strings.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/update/app_update.dart';
import 'package:in_election/features/comments/presentation/comment_translation.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';

/// Records the paths asked for and answers an empty feed page.
class _RecordingClient extends ApiClient {
  final List<String> paths = [];
  @override
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) => get(path);
  @override
  Future<dynamic> get(String path) async {
    paths.add(path);
    return {'items': <dynamic>[], 'nextCursor': null};
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    RemoteStrings.reset();
    RemoteStrings.transport = null;
    await OnboardingStorage.init();
    OnboardingStorage.setLanguages(kAppLanguages);
    AppLocalizations.current = const AppLocalizations(Locale('en'));
  });

  group('Translate under a comment', () {
    test('is offered when the comment is in another script', () {
      expect(offersTranslation('BJP should focus on jobs', 'hi'), isTrue);
      expect(offersTranslation('नौकरियाँ ज़रूरी हैं', 'en'), isTrue);
      expect(offersTranslation('నేను అంగీకరిస్తున్నాను', 'or'), isTrue);
    });

    test('is not offered in the reader’s own script, or for no words', () {
      expect(offersTranslation('नौकरियाँ ज़रूरी हैं', 'hi'), isFalse);
      expect(offersTranslation('Well said', 'en'), isFalse);
      expect(offersTranslation('🔥🔥 100%', 'hi'), isFalse);
      expect(offersTranslation('ଭଲ କଥା 👍', 'or'), isFalse);
    });

    test(
      'goes by most of the letters, so a name in English does not count',
      () {
        expect(
          offersTranslation('मोदी जी ने BJP की बैठक में कहा', 'hi'),
          isFalse,
        );
      },
    );
  });

  group('Labels from the API', () {
    test('override the shipped table, and fall back to it', () async {
      RemoteStrings.transport = MockClient((request) async {
        if (request.url.path.endsWith('/languages')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'code': 'en',
                  'englishName': 'English',
                  'nativeName': 'English',
                  'news': true,
                  'alerts': true,
                },
                {
                  'code': 'hi',
                  'englishName': 'Hindi',
                  'nativeName': 'हिन्दी',
                  'news': true,
                  'alerts': true,
                },
                {
                  'code': 'ta',
                  'englishName': 'Tamil',
                  'nativeName': 'தமிழ்',
                  'news': false,
                  'alerts': false,
                },
              ]),
            ),
            200,
          );
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'language': 'hi',
              'version': 'v1',
              'strings': {'Save': 'सेव करें'},
            }),
          ),
          200,
        );
      });
      await RemoteStrings.refresh('hi');
      const hindi = AppLocalizations(Locale('hi'));

      expect(hindi.t('Save'), 'सेव करें');
      expect(
        hindi.t('Share'),
        'साझा करें',
        reason: 'shipped table still applies',
      );
      expect(OnboardingStorage.languages.map((l) => l.code), [
        'en',
        'hi',
        'ta',
      ]);
      expect(RemoteStrings.changes.value, greaterThan(0));
    });

    test('an unchanged table is a 304 and keeps the cached labels', () async {
      SharedPreferences.setMockInitialValues({
        'remote_strings_hi': jsonEncode({'Save': 'सेव करें'}),
        'remote_strings_version_hi': 'v1',
      });
      await RemoteStrings.init();
      String? sentEtag;
      RemoteStrings.transport = MockClient((request) async {
        if (request.url.path.endsWith('/languages'))
          return http.Response('[]', 200);
        sentEtag = request.headers['If-None-Match'];
        return http.Response('', 304);
      });
      await RemoteStrings.refresh('hi');

      expect(sentEtag, '"v1"');
      expect(const AppLocalizations(Locale('hi')).t('Save'), 'सेव करें');
    });

    test('offline, the shipped languages and labels stand', () async {
      RemoteStrings.transport = MockClient(
        (_) async => throw Exception('offline'),
      );
      await RemoteStrings.refresh('te');
      expect(OnboardingStorage.languages.map((l) => l.code), [
        'en',
        'hi',
        'te',
        'or',
      ]);
    });
  });

  group('Alerts in the reader’s language', () {
    test('topics end in the language when its alerts are translated', () async {
      await OnboardingStorage.setLanguage('hi');
      expect(
        PushNotifications.topicName(AlertTopic.summaries),
        'news-summaries-hi',
      );
      expect(
        PushNotifications.topicName(AlertTopic.highPriority),
        endsWith('-hi'),
      );
      expect(StoryFollows.topicOf('abc'), 'story-abc-hi');
    });

    test(
      'English, and a language with English alerts, keep the plain topics',
      () async {
        await OnboardingStorage.setLanguage('en');
        expect(
          PushNotifications.topicName(AlertTopic.summaries),
          'news-summaries',
        );
        OnboardingStorage.setLanguages([
          ...kAppLanguages,
          const AppLanguage(
            code: 'ta',
            nativeName: 'தமிழ்',
            englishName: 'Tamil',
            alerts: false,
            news: false,
          ),
        ]);
        await OnboardingStorage.setLanguage('ta');
        expect(OnboardingStorage.languageCode, 'ta');
        expect(StoryFollows.topicOf('abc'), 'story-abc');
      },
    );
  });

  group('Feed tabs', () {
    test(
      'ask the API for the tab, and Following for the followed stories',
      () async {
        final client = _RecordingClient();
        final repo = NewsRepository(client: client);
        await repo.getFeed(tab: FeedTab.goodNews);
        await repo.getFeed(tab: FeedTab.top, before: 'c1');
        await repo.getFeed(tab: FeedTab.following, following: ['i1', 'i2']);
        await repo.getFeed();

        expect(client.paths, [
          '/api/NewsFeed?limit=25&tab=good',
          '/api/NewsFeed?limit=25&before=c1&tab=top',
          '/api/NewsFeed?limit=25&tab=following&incidents=i1,i2',
          '/api/NewsFeed?limit=25',
        ]);
      },
    );

    test('Following with nothing followed asks for nothing', () async {
      final client = _RecordingClient();
      final page = await NewsRepository(
        client: client,
      ).getFeed(tab: FeedTab.following);
      expect(page.items, isEmpty);
      expect(client.paths, isEmpty);
    });
  });

  group('Update prompt', () {
    const available = AppUpdateInfo(
      latestVersion: '1.0.30',
      updateAvailable: true,
    );

    test(
      'shows for a newer version until put off, then not for three days',
      () async {
        expect(await AppUpdates.shouldPrompt(available), isTrue);
        await AppUpdates.putOff(available);
        expect(await AppUpdates.shouldPrompt(available), isFalse);
        expect(
          await AppUpdates.shouldPrompt(
            available,
            now: DateTime.now().add(const Duration(days: 4)),
          ),
          isTrue,
        );
        // A newer version still is not held back by putting off the last one.
        expect(
          await AppUpdates.shouldPrompt(
            const AppUpdateInfo(latestVersion: '1.0.31', updateAvailable: true),
          ),
          isTrue,
        );
      },
    );

    test('a required update is never put off; no update, no prompt', () async {
      const required = AppUpdateInfo(
        latestVersion: '1.0.30',
        updateAvailable: true,
        updateRequired: true,
      );
      await AppUpdates.putOff(required);
      expect(await AppUpdates.shouldPrompt(required), isTrue);
      expect(await AppUpdates.shouldPrompt(const AppUpdateInfo()), isFalse);
    });

    testWidgets('a required update has no Later', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppUpdateSheet(
              info: AppUpdateInfo(
                latestVersion: '2.0.0',
                updateAvailable: true,
                updateRequired: true,
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(AppUpdateSheet.updateKey), findsOneWidget);
      expect(find.byKey(AppUpdateSheet.laterKey), findsNothing);
      expect(find.text('Update required'), findsOneWidget);
    });
  });

  test(
    'party roles read in the reader’s language and stay readable otherwise',
    () {
      AppLocalizations.current = const AppLocalizations(Locale('hi'));
      expect(localRole('President'), 'अध्यक्ष');
      expect(localRole('NotableLeader'), 'प्रमुख नेता');
      expect(localRole('Founder (2009 revival)'), 'Founder (2009 revival)');
      AppLocalizations.current = const AppLocalizations(Locale('en'));
      expect(localRole('ParliamentaryLeader'), 'Parliamentary Leader');
    },
  );
}

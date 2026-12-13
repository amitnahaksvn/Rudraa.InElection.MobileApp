import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/followed_stories_page.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';

const _bihar = '0123456789abcdef01234567';
const _delhi = '89abcdef0123456789abcdef';
const _gone = 'fedcba9876543210fedcba98';

NewsArticle _article(String incidentId, String name) => NewsArticle(
  id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
  title: 'A development',
  summary: '',
  source: 'Source',
  url: 'https://example.com',
  category: 'News',
  incidentId: incidentId,
  incidentName: name,
  eventCount: 4,
);

/// The API as the follows see it: a list, and what was posted and deleted.
class _Api extends ApiClient {
  final List<Map<String, dynamic>> server;
  // Rows typed as the API's JSON decodes them.
  final posted = <String>[];
  final deleted = <String>[];
  _Api(this.server);

  @override
  Future<dynamic> get(String path) async => server;

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    posted.add(body['incidentId'] as String);
    return true;
  }

  @override
  Future<dynamic> delete(String path) async {
    final id = path.split('/').last;
    deleted.add(id);
    server.removeWhere((row) => row['incidentId'] == id);
    return true;
  }
}

Future<void> _reset({bool signedIn = false}) async {
  SharedPreferences.setMockInitialValues({});
  StoryFollows.debugReset();
  await TokenStorage.init();
  if (signedIn) await TokenStorage.save('token', phoneNumber: '+911234567890');
  await StoryFollows.init();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('A guest can follow and unfollow; it is kept on the device', () async {
    await _reset();
    final api = _Api([]);
    StoryFollows.client = api;

    await StoryFollows.follow(_article(_bihar, 'Bihar election'));
    expect(StoryFollows.isFollowing(_bihar), isTrue);
    expect(StoryFollows.follows.value[_bihar]!.name, 'Bihar election');
    // Not signed in: nothing sent to the API.
    expect(api.posted, isEmpty);

    await StoryFollows.init();
    expect(
      StoryFollows.isFollowing(_bihar),
      isTrue,
      reason: 'survives a restart',
    );

    await StoryFollows.unfollow(_bihar);
    expect(StoryFollows.isFollowing(_bihar), isFalse);
    expect(StoryFollows.topicOf(_bihar), 'story-$_bihar');
  });

  test('Signed in, a follow and an unfollow reach the API', () async {
    await _reset(signedIn: true);
    final api = _Api([]);
    StoryFollows.client = api;
    await StoryFollows.follow(_article(_bihar, 'Bihar election'));
    await StoryFollows.unfollow(_bihar);
    expect(api.posted, [_bihar]);
    expect(api.deleted, [_bihar]);
  });

  test(
    'Sync merges the account and the device: guest follows join the '
    'account, the account\'s reach the device, missed unfollows are sent',
    () async {
      await _reset();
      StoryFollows.client = _Api([]);
      // As a guest: follows Bihar, and unfollows a story another device added.
      await StoryFollows.follow(_article(_bihar, 'Bihar election'));
      await StoryFollows.unfollow(_gone);

      final api = _Api(<Map<String, dynamic>>[
        {
          'incidentId': _delhi,
          'name': 'Delhi air',
          'followedAt': '2026-10-20T10:00:00Z',
        },
        {
          'incidentId': _gone,
          'name': 'Unfollowed here',
          'followedAt': '2026-10-19T10:00:00Z',
        },
      ]);
      StoryFollows.client = api;
      // Signing in syncs by itself; asking as well shares that one sync.
      await TokenStorage.save('token', phoneNumber: '+911234567890');
      await StoryFollows.sync();

      expect(api.deleted, [_gone]);
      expect(api.posted, [_bihar]);
      expect(StoryFollows.follows.value.keys.toSet(), {_bihar, _delhi});
    },
  );

  test('Signing out takes the account\'s follows off the device; signing in '
      'brings them back without a restart', () async {
    final api = _Api(<Map<String, dynamic>>[
      {
        'incidentId': _delhi,
        'name': 'Delhi air',
        'followedAt': '2026-10-20T10:00:00Z',
      },
    ]);
    await _reset();
    StoryFollows.client = api;

    await TokenStorage.save('token', phoneNumber: '+911234567890');
    await StoryFollows.sync();
    expect(StoryFollows.follows.value.keys, [_delhi]);

    await TokenStorage.clear();
    await Future<void>.delayed(Duration.zero);
    expect(StoryFollows.follows.value, isEmpty);
    expect(api.deleted, isEmpty, reason: 'they stay on the account');

    await TokenStorage.save('token', phoneNumber: '+911234567890');
    await StoryFollows.sync();
    expect(StoryFollows.follows.value.keys, [_delhi]);
  });

  testWidgets(
    'The button follows with no snackbar; the list shows it and unfollows',
    (tester) async {
      await _reset();
      StoryFollows.client = _Api([]);
      final article = _article(_bihar, 'Bihar election');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: FollowStoryButton(article: article)),
          ),
        ),
      );
      // A round bell, not a word: named by its tooltip and for a screen reader.
      expect(find.byTooltip('Follow this story'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(FollowStoryButton.buttonKey)),
        const Size(40, 40),
      );
      await tester.tap(find.byKey(FollowStoryButton.buttonKey));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unfollow this story'), findsOneWidget);
      // The bell says it; no snackbar arrives seconds later.
      expect(find.byType(SnackBar), findsNothing);

      await tester.pumpWidget(const MaterialApp(home: FollowedStoriesPage()));
      await tester.pumpAndSettle();
      expect(find.text('Bihar election'), findsOneWidget);
      await tester.tap(find.text('Unfollow'));
      await tester.pumpAndSettle();
      expect(find.text('No followed stories yet'), findsOneWidget);
      expect(StoryFollows.isFollowing(_bihar), isFalse);
    },
  );
}

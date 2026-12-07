import 'package:flutter/rendering.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/comments/data/comment_repository.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/comments/data/comments_realtime.dart';
import 'package:in_election/features/comments/domain/comment.dart';
import 'package:in_election/features/comments/presentation/comments_cubit.dart';
import 'package:in_election/features/comments/presentation/comments_sheet.dart';
import 'package:in_election/features/profile/domain/entities/user_profile.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

Map<String, dynamic> _comment(
  int id,
  String body, {
  String author = 'Asha Rao',
  int likes = 0,
  int replies = 0,
  int? parent,
  String? replyTo,
}) => {
  'id': id,
  'articleId': 'art1',
  'parentCommentId': parent,
  'body': body,
  'authorName': author,
  'replyToName': replyTo,
  'likeCount': likes,
  'replyCount': replies,
  'likedByMe': false,
  'isMine': false,
  'isPinned': false,
  'isHidden': false,
  'isEdited': false,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
};

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

CommentRepository _repo(List<String> calls, {bool closed = false}) =>
    CommentRepository(
      ApiClient(
        baseUrl: 'http://test',
        transport: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}?${req.url.query}');
          if (req.url.path.endsWith('/replies')) {
            return _json({
              'items': [
                _comment(
                  11,
                  'Agreed 👏',
                  parent: 1,
                  replyTo: 'Asha Rao',
                  author: 'Ravi',
                ),
              ],
              'total': 1,
              'hasMore': false,
              'isClosed': closed,
            });
          }
          return _json({
            'items': [
              _comment(1, 'Great read 🔥', likes: 3, replies: 1),
              _comment(2, 'जय हिन्द', author: 'Meena'),
            ],
            'total': 2,
            'hasMore': false,
            'isClosed': closed,
          });
        }),
      ),
    );

/// A live channel the test drives by hand.
class FakeRealtime implements CommentsRealtime {
  final _events = StreamController<CommentEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();
  String? joined;
  int stops = 0;

  @override
  Stream<CommentEvent> get events => _events.stream;

  @override
  Stream<void> get reconnected => _reconnected.stream;

  @override
  Future<void> start(String articleId) async => joined = articleId;

  @override
  Future<void> stop() async => stops++;

  void emit(CommentEvent event) => _events.add(event);
  void reconnect() => _reconnected.add(null);
}

Future<void> _open(
  WidgetTester tester,
  CommentRepository repo, {
  CommentsRealtime? realtime,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showCommentsSheet(
            context,
            'art1',
            repository: repo,
            realtime: realtime ?? FakeRealtime(),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  // Hidden in the app for now; its behaviour and layout are still checked.
  setUpAll(() => ImmersiveArticleView.showCommentButton = true);
  testWidgets('lists comments for the article with likes and reply counts', (
    tester,
  ) async {
    final calls = <String>[];
    await _open(tester, _repo(calls));

    expect(calls.first, contains('/api/Comments/article/art1'));
    expect(
      find.textContaining('Great read 🔥', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('जय हिन्द', findRichText: true), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('View 1 reply'), findsOneWidget);
  });

  testWidgets('comments keep a margin from both screen edges', (tester) async {
    await _open(tester, _repo([]));
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;

    final avatar = tester.getRect(find.byType(CircleAvatar).first);
    final heart = tester.getRect(find.byIcon(Icons.favorite_border).first);
    expect(avatar.left, greaterThanOrEqualTo(16));
    expect(width - heart.right, greaterThanOrEqualTo(16));
  });

  testWidgets('opening replies fetches them and shows the @mention', (
    tester,
  ) async {
    final calls = <String>[];
    await _open(tester, _repo(calls));

    await tester.tap(find.text('View 1 reply'));
    await tester.pumpAndSettle();

    expect(calls.any((c) => c.contains('/api/Comments/1/replies')), isTrue);
    expect(
      find.textContaining('Agreed 👏', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('@Asha Rao', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Hide replies'), findsOneWidget);
  });

  testWidgets(
    'the replies link sits close under its comment, and Hide replies under the last reply',
    (tester) async {
      await _open(tester, _repo([]));

      // "View 1 reply" under the first comment's own "Reply".
      final replyWord = tester.getRect(find.text('Reply').first);
      final view = tester.getRect(find.text('View 1 reply'));
      expect(view.top - replyWord.bottom, lessThan(14));

      await tester.tap(find.text('View 1 reply'));
      await tester.pumpAndSettle();

      // "Hide replies" under the last reply's own "Reply".
      final replyWords = find.text('Reply');
      final lastReply = tester.getRect(replyWords.at(1));
      final hide = tester.getRect(find.text('Hide replies'));
      expect(hide.top - lastReply.bottom, lessThan(14));
    },
  );

  testWidgets('a guest sees a sign-in prompt instead of the composer', (
    tester,
  ) async {
    await _open(tester, _repo([]));

    expect(find.text('Sign in to join the conversation'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a closed article says comments are off', (tester) async {
    await _open(tester, _repo([], closed: true));

    expect(
      find.text('Comments are turned off for this story.'),
      findsOneWidget,
    );
  });

  test('timeAgo reads like Instagram', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 5)), now: now), 'now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5m');
    expect(timeAgo(now.subtract(const Duration(hours: 2)), now: now), '2h');
    expect(timeAgo(now.subtract(const Duration(days: 3)), now: now), '3d');
    expect(timeAgo(now.subtract(const Duration(days: 15)), now: now), '2w');
  });

  Future<void> showStory(WidgetTester tester, NewsArticle article) async {
    tester.view.physicalSize = const Size(390 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImmersiveArticleView(
            article: article,
            colors: AppColorScheme.light,
            isLiked: false,
            isSaved: false,
            onLike: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const why = ['Restarts stalled talks.', 'Aims to address the conflict.'];

  testWidgets(
    'with a chronology, the button ends the Story so far row, after the '
    'arrow that follows the words',
    (tester) async {
      await showStory(
        tester,
        const NewsArticle(
          id: 'art1',
          title: 'A story',
          summary: 'A short summary.',
          source: 'Source',
          url: 'https://example.com',
          category: 'News',
          incidentId: 'inc',
          eventCount: 4,
          whyItMatters: why,
        ),
      );

      final words = tester.getRect(find.textContaining('Story so far'));
      final arrow = tester.getRect(find.byIcon(Icons.chevron_right));
      final button = tester.getRect(find.bySemanticsLabel('Comments'));
      // The arrow comes straight after the words, not at the far edge.
      expect(arrow.left - words.right, lessThan(12));
      // The button is level with them, at the end of the row.
      // A little below the row's centre line.
      final bubble = tester.getRect(
        find.byKey(ImmersiveArticleView.commentButtonKey),
      );
      expect(bubble.center.dy - words.center.dy, inInclusiveRange(1, 14));
      expect(button.left, greaterThan(arrow.right));
      expect(button.right, greaterThan(390 - 40));
    },
  );

  testWidgets(
    'with no chronology, the button shares the row with Why it matters',
    (tester) async {
      await showStory(
        tester,
        const NewsArticle(
          id: 'art1',
          title: 'A story',
          summary: 'A short summary.',
          source: 'Source',
          url: 'https://example.com',
          category: 'News',
          whyItMatters: why,
        ),
      );

      final box = tester.getRect(
        find.byKey(ImmersiveArticleView.whyItMattersKey),
      );
      final button = tester.getRect(find.bySemanticsLabel('Comments'));
      expect(find.textContaining('Story so far'), findsNothing);
      // Beside the points and level with them; the points stop before it.
      expect(button.left, greaterThanOrEqualTo(box.right));
      expect(button.center.dy, closeTo(box.center.dy, 30));
      expect(button.right, greaterThan(390 - 40));
    },
  );

  testWidgets('with neither, the button has a row of its own at the right', (
    tester,
  ) async {
    await showStory(
      tester,
      const NewsArticle(
        id: 'art1',
        title: 'A story',
        summary: 'A short summary.',
        source: 'Source',
        url: 'https://example.com',
        category: 'News',
      ),
    );

    final summary = tester.getRect(find.text('A short summary.'));
    final button = tester.getRect(find.bySemanticsLabel('Comments'));
    expect(find.textContaining('Story so far'), findsNothing);
    // Under the summary, at the right edge, and not in the photo's pill.
    expect(button.top, greaterThanOrEqualTo(summary.bottom));
    expect(button.right, greaterThan(390 - 40));
    expect(find.byTooltip('Comments'), findsNothing);
  });

  testWidgets('a guest who taps the comment button is asked to sign in', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImmersiveArticleView(
            article: const NewsArticle(
              id: 'art1',
              title: 'A story',
              summary: '',
              source: 'Source',
              url: 'https://example.com',
              category: 'News',
            ),
            colors: AppColorScheme.light,
            isLiked: false,
            isSaved: false,
            onLike: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Comments'));
    await tester.pumpAndSettle();

    expect(find.text('Join the conversation'), findsOneWidget);
    expect(find.text('Continue to sign in'), findsOneWidget);
    // Nothing of the comments is shown until they have.
    expect(find.text('Comments'), findsNothing);
  });

  group('dislike', () {
    late List<String> calls;

    CommentRepository repo({bool failing = false}) => CommentRepository(
      ApiClient(
        baseUrl: 'http://test',
        transport: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (failing && req.url.path.endsWith('/dislike')) {
            return http.Response('boom', 500);
          }
          if (req.url.path.endsWith('/dislike')) {
            return _json({'liked': false, 'likeCount': 0, 'disliked': true});
          }
          return _json({
            'items': [
              {..._comment(1, 'Great read', likes: 1), 'likedByMe': true},
            ],
            'total': 1,
            'hasMore': false,
            'isClosed': false,
          });
        }),
      ),
    );

    setUp(() => calls = []);

    test('takes back the like, and calls the API', () async {
      final cubit = CommentsCubit('art1', repo());
      await cubit.load();
      final comment = cubit.state.items.single;
      expect(comment.likedByMe, isTrue);

      await cubit.toggleDislike(comment);

      final now = cubit.state.items.single;
      expect(now.dislikedByMe, isTrue);
      expect(now.likedByMe, isFalse);
      expect(now.likeCount, 0);
      expect(calls, contains('POST /api/Comments/1/dislike'));
    });

    test('goes back when the request fails', () async {
      final cubit = CommentsCubit('art1', repo(failing: true));
      await cubit.load();

      await cubit.toggleDislike(cubit.state.items.single);

      final now = cubit.state.items.single;
      expect(now.dislikedByMe, isFalse);
      expect(now.likedByMe, isTrue);
      expect(now.likeCount, 1);
      expect(cubit.state.notice, isNotNull);
    });
  });

  test('a profile is complete with a name and a date of birth', () {
    expect(UserProfile.empty.isComplete, isFalse);
    expect(
      const UserProfile(firstName: 'Asha', lastName: 'Rao').isComplete,
      isFalse,
    );
    expect(
      UserProfile(
        firstName: 'Asha',
        lastName: ' ',
        dateOfBirth: DateTime(1990),
      ).isComplete,
      isFalse,
    );
    expect(
      UserProfile(
        firstName: 'Asha',
        lastName: 'Rao',
        dateOfBirth: DateTime(1990),
      ).isComplete,
      isTrue,
    );
  });

  group('replying, signed in', () {
    late List<String> calls;
    late List<String> bodies;

    CommentRepository repo() => CommentRepository(
      ApiClient(
        baseUrl: 'http://test',
        transport: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'POST') {
            bodies.add(req.body);
            return _json(_comment(9, 'my reply', parent: 1));
          }
          if (req.url.path.endsWith('/replies')) {
            return _json({
              'items': [_comment(9, 'my reply', parent: 1)],
              'total': 1,
              'hasMore': false,
              'isClosed': false,
            });
          }
          return _json({
            'items': [
              {..._comment(1, 'My own comment'), 'isMine': true},
            ],
            'total': 1,
            'hasMore': false,
            'isClosed': false,
          });
        }),
      ),
    );

    setUp(() async {
      calls = [];
      bodies = [];
      SharedPreferences.setMockInitialValues({});
      await TokenStorage.init();
      await TokenStorage.save('token', phoneNumber: '+911234567890');
    });

    tearDown(() => TokenStorage.clear());

    testWidgets('tapping Reply on my own comment focuses the box and I can '
        'type and post', (tester) async {
      await _open(tester, repo());
      final before = tester.state(find.byType(EditableText));

      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();

      // The very same field, still focused: it was not rebuilt from nothing
      // when the bar appeared, which is what made typing impossible.
      expect(tester.state(find.byType(EditableText)), same(before));
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );

      // The reply is shown above the box, and the box is ready to type in.
      expect(find.text('Replying to Asha Rao'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.enterText(find.byType(TextField), 'my reply');
      await tester.pump();
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      expect(bodies.single, contains('"replyToCommentId":1'));
      expect(bodies.single, contains('my reply'));
      // Posted: the "Replying to" bar is gone again.
      expect(find.text('Replying to Asha Rao'), findsNothing);
    });

    testWidgets('the reply line is part of the box, and its cross cancels', (
      tester,
    ) async {
      await _open(tester, repo());
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();

      // One box holds both the line saying who is answered and the field.
      final line = tester.getRect(find.text('Replying to Asha Rao'));
      final field = tester.getRect(find.byType(TextField));
      final box = tester.getRect(
        find
            .ancestor(
              of: find.byType(TextField),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(box.contains(line.center), isTrue);
      expect(box.contains(field.center), isTrue);
      expect(line.bottom, lessThanOrEqualTo(field.top + 1));

      await tester.tap(find.bySemanticsLabel('Cancel reply'));
      await tester.pumpAndSettle();
      expect(find.text('Replying to Asha Rao'), findsNothing);
    });

    testWidgets('the box stays above the keyboard while replying', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await _open(tester, repo());

      // A 300pt keyboard comes up.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();

      final box = tester.getRect(find.byType(TextField));
      expect(box.bottom, lessThanOrEqualTo(800 - 300));
      expect(box.top, greaterThan(0));
      // And the bar saying who is being answered is just above it.
      final bar = tester.getRect(find.text('Replying to Asha Rao'));
      expect(bar.bottom, lessThanOrEqualTo(box.top));
    });
  });

  group('live updates', () {
    Comment fromServer(int id, String body, {int? parent}) =>
        Comment.fromJson(_comment(id, body, author: 'Ravi', parent: parent));

    /// A cubit with comment 1 (two replies) and 2 loaded, listening to [live].
    Future<CommentsCubit> opened(
      FakeRealtime live, {
      List<String>? calls,
    }) async {
      final cubit = CommentsCubit(
        'art1',
        CommentRepository(
          ApiClient(
            baseUrl: 'http://test',
            transport: MockClient((req) async {
              calls?.add('${req.method} ${req.url.path}');
              if (req.url.path.endsWith('/replies')) {
                return _json({
                  'items': [_comment(11, 'first reply', parent: 1)],
                  'total': 1,
                  'hasMore': false,
                  'isClosed': false,
                });
              }
              return _json({
                'items': [
                  _comment(1, 'one', replies: 1, likes: 2),
                  _comment(2, 'two'),
                ],
                'total': 2,
                'hasMore': false,
                'isClosed': false,
              });
            }),
          ),
        ),
        live,
      );
      await cubit.load();
      await cubit.startRealtime();
      addTearDown(cubit.close);
      return cubit;
    }

    test('joins the article it is showing', () async {
      final live = FakeRealtime();
      await opened(live);
      expect(live.joined, 'art1');
    });

    test(
      'for a reader scrolled down, new comments wait behind a button, then go on top',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);
        cubit.setAtTop(false);

        live.emit(CommentAdded(fromServer(30, 'fresh')));
        live.emit(CommentAdded(fromServer(31, 'fresher')));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.items.map((c) => c.id), [
          1,
          2,
        ], reason: 'the list did not move');
        expect(cubit.state.pending.map((c) => c.id), [31, 30]);

        cubit.showPending();
        expect(cubit.state.items.map((c) => c.id), [31, 30, 1, 2]);
        expect(cubit.state.pending, isEmpty);
      },
    );

    test(
      'for a reader at the top, a new comment appears on its own with a message',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);

        live.emit(CommentAdded(fromServer(30, 'fresh')));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.items.map((c) => c.id), [30, 1, 2]);
        expect(cubit.state.pending, isEmpty);
        expect(cubit.state.fresh, 1);

        live.emit(CommentAdded(fromServer(31, 'fresher')));
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.items.map((c) => c.id), [31, 30, 1, 2]);
        expect(cubit.state.fresh, 2);
      },
    );

    test('the message goes away by itself', () async {
      final live = FakeRealtime();
      final cubit = await opened(live);
      live.emit(CommentAdded(fromServer(30, 'fresh')));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.fresh, 1);

      await Future<void>.delayed(
        CommentsCubit.freshMessageFor + const Duration(milliseconds: 100),
      );
      expect(cubit.state.fresh, 0);
      expect(cubit.state.items.first.id, 30, reason: 'the comment stays');
    });

    test(
      'once the reader scrolls away, the next ones wait behind the button',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);
        live.emit(CommentAdded(fromServer(30, 'first')));
        await Future<void>.delayed(Duration.zero);

        cubit.setAtTop(false);
        live.emit(CommentAdded(fromServer(31, 'second')));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.items.map((c) => c.id), [30, 1, 2]);
        expect(cubit.state.pending.map((c) => c.id), [31]);
      },
    );

    test(
      'a comment is applied once however many times it is announced',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);
        cubit.setAtTop(false);

        live.emit(CommentAdded(fromServer(30, 'fresh')));
        live.emit(CommentAdded(fromServer(30, 'fresh')));
        // One already on screen is not announced again either.
        live.emit(CommentAdded(fromServer(2, 'two')));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.pending.map((c) => c.id), [30]);
        expect(cubit.state.items, hasLength(2));
      },
    );

    test(
      'a reply bumps its comment\'s count and joins an open thread',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);
        await cubit.toggleReplies(cubit.state.items.first);

        live.emit(CommentAdded(fromServer(40, 'a reply', parent: 1)));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.items.first.replyCount, 2);
        expect(cubit.state.replies[1]!.items.map((c) => c.id), [11, 40]);
      },
    );

    test('a reply to a thread that is not open only bumps the count', () async {
      final live = FakeRealtime();
      final cubit = await opened(live);

      live.emit(CommentAdded(fromServer(40, 'a reply', parent: 1)));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.items.first.replyCount, 2);
      expect(cubit.state.replies[1], isNull);
    });

    test('removals, likes, edits and closing follow the server', () async {
      final live = FakeRealtime();
      final cubit = await opened(live);
      await cubit.toggleReplies(cubit.state.items.first);

      live.emit(const LikesChanged(1, 9));
      live.emit(
        CommentUpdated(
          Comment.fromJson({
            ..._comment(2, 'two, edited'),
            'isEdited': true,
            'isPinned': true,
          }),
        ),
      );
      live.emit(const CommentRemoved(11, 1));
      live.emit(const ThreadClosedChanged(true));
      await Future<void>.delayed(Duration.zero);

      final one = cubit.state.items.firstWhere((c) => c.id == 1);
      final two = cubit.state.items.firstWhere((c) => c.id == 2);
      expect(one.likeCount, 9);
      expect(one.replyCount, 0);
      expect(cubit.state.replies[1]!.items, isEmpty);
      expect(two.body, 'two, edited');
      expect(two.isEdited && two.isPinned, isTrue);
      expect(cubit.state.isClosed, isTrue);

      live.emit(const CommentRemoved(2, null));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.items.map((c) => c.id), [1]);
    });

    test(
      'a removed comment waiting behind the button is dropped from it',
      () async {
        final live = FakeRealtime();
        final cubit = await opened(live);

        live.emit(CommentAdded(fromServer(30, 'fresh')));
        live.emit(const CommentRemoved(30, null));
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.pending, isEmpty);
      },
    );

    test('with nothing on screen a new comment just appears', () async {
      final live = FakeRealtime();
      final cubit = CommentsCubit(
        'art1',
        CommentRepository(
          ApiClient(
            baseUrl: 'http://test',
            transport: MockClient(
              (req) async => _json({
                'items': [],
                'total': 0,
                'hasMore': false,
                'isClosed': false,
              }),
            ),
          ),
        ),
        live,
      );
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.startRealtime();

      live.emit(CommentAdded(fromServer(30, 'the first')));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.items.map((c) => c.id), [30]);
      expect(cubit.state.pending, isEmpty);
    });

    test('closing the sheet stops listening', () async {
      final live = FakeRealtime();
      final cubit = await opened(live);
      await cubit.close();
      expect(live.stops, greaterThan(0));
    });

    testWidgets('after a reconnect it catches up on what it missed', (
      tester,
    ) async {
      final live = FakeRealtime();
      final calls = <String>[];
      late CommentsCubit cubit;
      await tester.runAsync(
        () async => cubit = await opened(live, calls: calls),
      );
      final before = calls.length;

      live.reconnect();
      // Spread over up to two seconds so phones coming back together don't arrive together.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2300)),
      );

      expect(
        calls.length,
        greaterThan(before),
        reason: 'it read the first page again',
      );
      expect(cubit.state.items.map((c) => c.id), [
        1,
        2,
      ], reason: 'without a spinner or a jump');
    });

    testWidgets(
      'the sheet shows the new-comments button and the button brings them in',
      (tester) async {
        final live = FakeRealtime();
        await _open(tester, _repo([]), realtime: live);
        // Scrolled down: the reader keeps their place.
        BlocProvider.of<CommentsCubit>(
          tester.element(find.byType(ListView).first),
        ).setAtTop(false);

        live.emit(CommentAdded(fromServer(30, 'a brand new thought')));
        live.emit(CommentAdded(fromServer(31, 'and another')));
        await tester.pumpAndSettle();

        expect(find.text('2 new comments'), findsOneWidget);
        expect(
          find.textContaining('a brand new thought', findRichText: true),
          findsNothing,
        );

        await tester.tap(find.text('2 new comments'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('a brand new thought', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('2 new comments'), findsNothing);
      },
    );
  });

  group('messages from the server', () {
    // Exactly what the API's hub sent, captured from the server-side end-to-end test.
    const added =
        '{"id":1,"articleId":"art1","parentCommentId":null,"body":"Great read \\uD83D\\uDD25","authorId":"a","authorName":"Asha Rao","replyToName":null,"likeCount":0,"replyCount":0,"likedByMe":false,"dislikedByMe":false,"isMine":false,"isPinned":false,"isHidden":false,"isEdited":false,"createdAt":"2026-10-22T10:00:00+00:00","editedAt":null}';

    Map<String, dynamic> json(String text) =>
        jsonDecode(text) as Map<String, dynamic>;

    test('a comment is parsed with its emoji and no per-reader fields', () {
      final event = parseCommentEvent('CommentAdded', json(added));

      expect(event, isA<CommentAdded>());
      final c = (event! as CommentAdded).comment;
      expect(c.id, 1);
      expect(c.articleId, 'art1');
      expect(c.body, 'Great read 🔥');
      expect(c.authorName, 'Asha Rao');
      expect(c.parentCommentId, isNull);
      expect(c.isMine, isFalse);
      expect(c.likedByMe, isFalse);
    });

    test('likes, removals and closing are parsed', () {
      final likes = parseCommentEvent(
        'LikesChanged',
        json('{"commentId":1,"likeCount":1}'),
      );
      final removed = parseCommentEvent(
        'CommentRemoved',
        json('{"commentId":1,"parentCommentId":null}'),
      );
      final reply = parseCommentEvent(
        'CommentRemoved',
        json('{"commentId":5,"parentCommentId":2}'),
      );
      final closed = parseCommentEvent(
        'ThreadClosedChanged',
        json('{"isClosed":true}'),
      );

      expect((likes! as LikesChanged).likeCount, 1);
      expect((removed! as CommentRemoved).commentId, 1);
      expect((removed as CommentRemoved).parentCommentId, isNull);
      expect((reply! as CommentRemoved).parentCommentId, 2);
      expect((closed! as ThreadClosedChanged).isClosed, isTrue);
    });

    test('a message this app does not know is ignored', () {
      expect(parseCommentEvent('SomethingNew', {}), isNull);
    });
  });

  testWidgets(
    'the title is centred and the sort sits at the right without touching it',
    (tester) async {
      await _open(tester, _repo([]));
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;

      final title = tester.getRect(find.text('Comments'));
      final sort = tester.getRect(find.text('Top'));

      expect((title.center.dx - width / 2).abs(), lessThan(2));
      expect(sort.left, greaterThan(title.right));
      expect(width - sort.right, greaterThanOrEqualTo(12));
    },
  );

  testWidgets('a pinned comment says it is pinned', (tester) async {
    await _open(
      tester,
      CommentRepository(
        ApiClient(
          baseUrl: 'http://test',
          transport: MockClient(
            (req) async => _json({
              'items': [
                {..._comment(1, 'pinned one'), 'isPinned': true},
                _comment(2, 'ordinary one'),
              ],
              'total': 2,
              'hasMore': false,
              'isClosed': false,
            }),
          ),
        ),
      ),
    );

    expect(find.text('Pinned'), findsOneWidget);
  });

  group('the sheet on every screen size', () {
    const longName = 'Bhavana Venkataraghavan Ramanathan-Subramaniam';
    final longBody =
        'This is a long comment that goes on and on about the talks, the timeline, '
        'the prices, the farmers and everything else readers might want to say 🔥👏🙏 '
        'सरकार को इस पर जल्द से जल्द स्पष्ट जानकारी देनी चाहिए ताकि सभी को पता चले। '
        'Averyveryverylongwordwithoutanyspacesatalltoseehowthelayoutcopeswithit';

    CommentRepository busy() => CommentRepository(
      ApiClient(
        baseUrl: 'http://test',
        transport: MockClient((req) async {
          if (req.url.path.endsWith('/replies')) {
            return _json({
              'items': [
                {
                  ..._comment(
                    11,
                    longBody,
                    parent: 1,
                    replyTo: longName,
                    author: longName,
                    likes: 1234,
                  ),
                  'isMine': true,
                },
              ],
              'total': 1,
              'hasMore': false,
              'isClosed': false,
            });
          }
          return _json({
            'items': [
              {
                ..._comment(
                  1,
                  longBody,
                  author: longName,
                  likes: 1234567,
                  replies: 1,
                ),
                'isPinned': true,
                'likedByMe': true,
                'isEdited': true,
              },
              _comment(2, 'Short one', author: 'Al'),
              {
                ..._comment(3, longBody, author: longName),
                'isHidden': true,
                'isMine': true,
              },
            ],
            'total': 3,
            'hasMore': false,
            'isClosed': false,
          });
        }),
      ),
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await TokenStorage.init();
      await TokenStorage.save('token', phoneNumber: '+911234567890');
    });
    tearDown(() => TokenStorage.clear());

    const screens = <String, Size>{
      'small Android 320x568': Size(320, 568),
      'Android 360x640': Size(360, 640),
      'iPhone SE 375x667': Size(375, 667),
      'iPhone 14 390x844': Size(390, 844),
      'iPhone 17 402x874': Size(402, 874),
      'iPhone Plus 430x932': Size(430, 932),
      'iPad window 600x800': Size(600, 800),
    };

    for (final scale in const [1.0, 1.5])
      for (final MapEntry(key: name, value: size) in screens.entries) {
        testWidgets(
          '$name at ${scale}x text: nothing overflows, no comment is cut, nothing leaves the screen',
          (tester) async {
            tester.view.physicalSize = size * 3;
            tester.view.devicePixelRatio = 3;
            addTearDown(tester.view.reset);
            await _open(tester, busy());
            // A reader scrolls to what they want on a small screen, where a long
            // comment can fill the whole list.
            await tester.ensureVisible(find.text('View 1 reply'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('View 1 reply'));
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.text('Reply').first);
            await tester.pumpAndSettle();
            // Tap Reply, and then the keyboard comes up, as it does for a reader.
            await tester.tap(find.text('Reply').first);
            await tester.pumpAndSettle();
            tester.view.viewInsets = FakeViewPadding(
              bottom: (size.height * 0.36) * 3,
            );
            addTearDown(tester.view.resetViewInsets);
            await tester.pumpAndSettle();

            // No overflow or layout error anywhere.
            expect(tester.takeException(), isNull);

            for (final element in find.byType(RichText).evaluate()) {
              final paragraph = element.renderObject! as RenderParagraph;
              if (paragraph.text.style?.fontFamily == 'MaterialIcons') continue;
              final text = paragraph.text.toPlainText();
              final rect =
                  paragraph.localToGlobal(Offset.zero) & paragraph.size;
              // The bodies are never truncated: only a name may end in "…", by design.
              if (text.contains('Averyvery')) {
                expect(
                  paragraph.didExceedMaxLines,
                  isFalse,
                  reason: 'comment cut: $text',
                );
              }
              // Nothing is drawn past the sides of the screen.
              expect(rect.left, greaterThanOrEqualTo(-0.5), reason: text);
              expect(
                rect.right,
                lessThanOrEqualTo(size.width + 0.5),
                reason: text,
              );
            }
            // The box is still on screen above the keyboard, with its reply line.
            final box = tester.getRect(find.byType(TextField));
            expect(
              box.bottom,
              lessThanOrEqualTo(size.height - size.height * 0.36 + 1),
            );
            expect(find.textContaining('Replying to'), findsOneWidget);
          },
        );
      }
  });
}

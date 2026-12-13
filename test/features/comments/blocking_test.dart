import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/comments/data/comment_repository.dart';
import 'package:in_election/features/comments/data/comments_realtime.dart';
import 'package:in_election/features/comments/domain/comment.dart';
import 'package:in_election/features/comments/presentation/blocked_accounts_page.dart';
import 'package:in_election/features/comments/presentation/comments_cubit.dart';
import 'package:in_election/features/comments/presentation/comments_sheet.dart';

Map<String, dynamic> _comment(
  int id,
  String body, {
  required String author,
  int? parent,
  int replies = 0,
}) => {
  'id': id,
  'articleId': 'art1',
  'parentCommentId': parent,
  'body': body,
  'authorId': 'id-$author',
  'authorName': author,
  'likeCount': 0,
  'replyCount': replies,
  'isMine': false,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
};

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// An API with Troll's comment, Asha's (with a reply from Troll and one from
/// Ravi), and a block list that starts with [blocked].
CommentRepository _repo(List<String> calls, {List<String> blocked = const []}) {
  final blocks = [...blocked];
  return CommentRepository(
    ApiClient(
      baseUrl: 'http://test',
      transport: MockClient((req) async {
        final path = req.url.path;
        calls.add('${req.method} $path');
        if (path.contains('/blocks')) {
          final who = path.split('/').last;
          if (req.method == 'POST') blocks.add(who);
          if (req.method == 'DELETE') blocks.remove(who);
          if (req.method != 'GET') return _json(true);
          return _json([
            for (final b in blocks)
              {
                'userId': b,
                'name': b.replaceFirst('id-', ''),
                'blockedAt': '2026-10-31T10:00:00Z',
              },
          ]);
        }
        if (path.endsWith('/replies')) {
          return _json({
            'items': [
              _comment(11, 'troll reply', author: 'Troll', parent: 2),
              _comment(12, 'kind reply', author: 'Ravi', parent: 2),
            ],
            'total': 2,
            'hasMore': false,
            'isClosed': false,
          });
        }
        return _json({
          'items': [
            _comment(1, 'abuse', author: 'Troll'),
            _comment(2, 'fair point', author: 'Asha', replies: 2),
          ],
          'total': 2,
          'hasMore': false,
          'isClosed': false,
        });
      }),
    ),
  );
}

class _Live implements CommentsRealtime {
  final _events = StreamController<CommentEvent>.broadcast();

  @override
  Stream<CommentEvent> get events => _events.stream;

  @override
  Stream<void> get reconnected => const Stream.empty();

  @override
  Future<void> start(String articleId) async {}

  @override
  Future<void> stop() async {}

  void add(Comment c) => _events.add(CommentAdded(c));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await TokenStorage.save('token', phoneNumber: '+911234567890');
  });

  tearDown(() => TokenStorage.clear());

  testWidgets(
    'the ⋯ on someone else\'s comment offers Report and Block, and blocking '
    'asks first, then takes their comments away',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCommentsSheet(
                context,
                'art1',
                repository: _repo(calls),
                realtime: _Live(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('abuse', findRichText: true), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('comment-more')).first);
      await tester.pumpAndSettle();
      expect(find.text('Report'), findsOneWidget);
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();

      expect(find.text('Block Troll?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Block'));
      await tester.pumpAndSettle();

      expect(calls, contains('POST /api/Comments/blocks/id-Troll'));
      expect(find.textContaining('abuse', findRichText: true), findsNothing);
      expect(
        find.textContaining('fair point', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Blocked. You won’t see their comments.'),
        findsOneWidget,
      );
    },
  );

  test('blocking takes the author\'s replies away too, and the count under '
      'the comment drops with them', () async {
    final cubit = CommentsCubit('art1', _repo([]), _Live());
    addTearDown(cubit.close);
    await cubit.load();
    final asha = cubit.state.items.last;
    await cubit.toggleReplies(asha);
    expect(cubit.state.replies[2]!.items, hasLength(2));

    await cubit.block(cubit.state.replies[2]!.items.first);

    expect(cubit.state.items.map((c) => c.id), [2]);
    expect(cubit.state.items.single.replyCount, 1);
    expect(cubit.state.replies[2]!.items.map((c) => c.id), [12]);
  });

  test('a blocked commenter\'s new comment never arrives live', () async {
    final live = _Live();
    final cubit = CommentsCubit('art1', _repo([], blocked: ['id-Troll']), live);
    addTearDown(cubit.close);
    await cubit.load();
    await cubit.startRealtime();
    await Future<void>.delayed(Duration.zero);

    live.add(Comment.fromJson(_comment(7, 'more abuse', author: 'Troll')));
    live.add(Comment.fromJson(_comment(8, 'welcome', author: 'Meena')));
    await Future<void>.delayed(Duration.zero);

    final shown = [...cubit.state.items, ...cubit.state.pending];
    expect(shown.map((c) => c.id), containsAll([8]));
    expect(shown.map((c) => c.id), isNot(contains(7)));
  });

  testWidgets('the blocked accounts page lists them and unblocks', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: BlockedAccountsPage(
          repository: _repo(calls, blocked: ['id-Troll', 'id-Spam']),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Troll'), findsOneWidget);
    expect(find.text('Spam'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('blocked:id-Troll')),
        matching: find.text('Unblock'),
      ),
    );
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /api/Comments/blocks/id-Troll'));
    expect(find.text('Troll'), findsNothing);
    expect(find.text('Spam'), findsOneWidget);
  });

  testWidgets('with nobody blocked, the page says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: BlockedAccountsPage(repository: _repo([]))),
    );
    await tester.pumpAndSettle();
    expect(find.text('You haven’t blocked anyone.'), findsOneWidget);
  });
}

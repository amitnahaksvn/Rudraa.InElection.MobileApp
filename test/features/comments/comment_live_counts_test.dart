// The count beside each story follows other readers' comments, live, on whichever screen the
// story is open: no reload.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/comments/data/comment_live_counts.dart';
import 'package:in_election/features/comments/data/comment_repository.dart';

Map<String, dynamic> _added(String articleId, int id, {int? parent}) => {
  'id': id,
  'articleId': articleId,
  'parentCommentId': parent,
  'body': 'hello',
  'authorId': 'u',
  'authorName': 'Ravi',
  'likeCount': 0,
  'replyCount': 0,
  'likedByMe': false,
  'dislikedByMe': false,
  'isMine': false,
  'isPinned': false,
  'isHidden': false,
  'isEdited': false,
  'createdAt': '2026-10-25T10:00:00Z',
};

void main() {
  late CommentRepository repo;
  late CommentLiveCounts live;
  var served = <String, int>{};

  setUp(() {
    served = {'a': 3, 'b': 0};
    repo = CommentRepository(
      ApiClient(
        baseUrl: 'http://test',
        transport: MockClient((req) async {
          final ids = (req.url.queryParameters['ids'] ?? '').split(',');
          return http.Response(
            '{${ids.where(served.containsKey).map((i) => '"$i":${served[i]}').join(',')}}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );
    CommentLiveCounts.enabled = false; // no socket: messages are fed in by hand
    live = CommentLiveCounts(repository: repo);
  });

  test('a comment on a watched story raises its count at once', () async {
    expect(await repo.countFor('a'), 3);
    final seen = <int>[];
    repo.countChanges
        .where((c) => c.articleId == 'a')
        .listen((c) => seen.add(c.count));
    live.watch('a');

    live.handle('CommentAdded', [_added('a', 10)]);
    live.handle('CommentAdded', [_added('a', 11)]);
    await Future<void>.delayed(Duration.zero);

    expect(seen, [4, 5]);
    expect(await repo.countFor('a'), 5);
  });

  test('a reply counts too', () async {
    await repo.countFor('a');
    live.watch('a');
    live.handle('CommentAdded', [_added('a', 12, parent: 10)]);
    expect(repo.knownCount('a'), 4);
  });

  test('a story that is not watched is left alone', () async {
    await repo.countFor('a');
    live.watch('b');
    live.handle('CommentAdded', [_added('a', 13)]);
    expect(repo.knownCount('a'), 3);
  });

  test('a count not yet read is not guessed at', () {
    live.watch('a');
    live.handle('CommentAdded', [_added('a', 14)]);
    expect(repo.knownCount('a'), isNull);
  });

  test('a message in a shape it does not know is ignored', () async {
    await repo.countFor('a');
    live.watch('a');
    live.handle('CommentAdded', ['not a map']);
    live.handle('CommentAdded', null);
    live.handle('SomethingNew', [_added('a', 15)]);
    expect(repo.knownCount('a'), 3);
  });

  test('at most four stories are watched; the longest-watched gives way', () {
    for (final id in ['s1', 's2', 's3', 's4', 's5']) {
      live.watch(id);
    }
    expect(live.watched, {'s2', 's3', 's4', 's5'});
  });

  test('releasing a story stops the watch, but not a second reader of it', () {
    final first = live.watch('a');
    final second = live.watch('a');
    first();
    expect(live.watched, {'a'});
    second();
    expect(live.watched, isEmpty);
  });

  test('a refresh reads the real count and announces a change', () async {
    await repo.countFor('a');
    final seen = <int>[];
    repo.countChanges.listen((c) => seen.add(c.count));
    served['a'] = 9;
    await repo.refreshCount('a');
    await Future<void>.delayed(Duration.zero);
    expect(seen, [9]);
    expect(repo.knownCount('a'), 9);
  });

  test('a count never goes below zero', () async {
    await repo.countFor('b');
    repo.adjustCount('b', -5);
    expect(repo.knownCount('b'), 0);
  });
}

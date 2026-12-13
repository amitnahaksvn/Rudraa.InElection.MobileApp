import 'dart:async';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/comment.dart';

/// Comments on news articles (`/api/Comments`). An article is identified by its
/// feed id, so nothing here needs the article itself.
class CommentRepository {
  final ApiClient _client;

  CommentRepository(this._client);

  /// The one the app uses: the client holds no state of its own, the session
  /// lives in `TokenStorage`.
  static final shared = CommentRepository(
    const ApiClient(baseUrl: kBaseUrl, timeout: Duration(seconds: 30)),
  );

  static const _base = '/api/Comments';
  static const pageSize = 20;

  Future<CommentPage> getComments(
    String articleId, {
    CommentSort sort = CommentSort.top,
    int page = 1,
  }) async {
    final data =
        await _client.get(
              '$_base/article/${Uri.encodeComponent(articleId)}'
              '?sort=${sort.apiValue}&page=$page&pageSize=$pageSize',
            )
            as Map<String, dynamic>;
    return CommentPage.fromJson(data);
  }

  Future<CommentPage> getReplies(int commentId, {int page = 1}) async {
    final data =
        await _client.get(
              '$_base/$commentId/replies?page=$page&pageSize=$pageSize',
            )
            as Map<String, dynamic>;
    return CommentPage.fromJson(data);
  }

  /// [commentId]'s text in [language] (`en`, `hi`, `te`, `or`), for the
  /// "Translate" link. The API translates each comment once per language and
  /// keeps it, so this is cheap to ask again; kept here too for the session,
  /// by the text it was asked for, so an edited comment is asked afresh.
  Future<CommentTranslation> translate(Comment comment, String language) {
    final key = '${comment.id}|$language|${comment.body}';
    return _translations[key] ??= _client
        .get('$_base/${comment.id}/translation?lang=$language')
        .then(
          (data) => CommentTranslation.fromJson(data as Map<String, dynamic>),
        )
        .catchError((Object error) {
          _translations.remove(key);
          throw error;
        });
  }

  final Map<String, Future<CommentTranslation>> _translations = {};

  /// Posts a comment, or a reply when [replyToCommentId] is given.
  Future<Comment> add(
    String articleId,
    String body, {
    int? replyToCommentId,
  }) async {
    final data =
        await _client.post('$_base/article/${Uri.encodeComponent(articleId)}', {
              'body': body,
              'replyToCommentId': replyToCommentId,
            })
            as Map<String, dynamic>;
    final created = Comment.fromJson(data);
    // The button shows it at once; the broadcast of the same comment, which
    // can arrive before or after this, is not counted a second time.
    countAdded(articleId, created.id);
    return created;
  }

  Future<Comment> edit(int commentId, String body) async {
    final data =
        await _client.put('$_base/$commentId', {'body': body})
            as Map<String, dynamic>;
    return Comment.fromJson(data);
  }

  Future<void> delete(int commentId) => _client.delete('$_base/$commentId');

  /// Likes or unlikes; returns the comment's new like count.
  Future<int> setLiked(int commentId, bool liked) async {
    final data =
        (liked
                ? await _client.post('$_base/$commentId/like', const {})
                : await _client.delete('$_base/$commentId/like'))
            as Map<String, dynamic>;
    return (data['likeCount'] as num?)?.toInt() ?? 0;
  }

  /// Dislikes or removes the dislike; returns the comment's like count, which
  /// a dislike may have lowered by taking back the reader's like.
  Future<int> setDisliked(int commentId, bool disliked) async {
    final data =
        (disliked
                ? await _client.post('$_base/$commentId/dislike', const {})
                : await _client.delete('$_base/$commentId/dislike'))
            as Map<String, dynamic>;
    return (data['likeCount'] as num?)?.toInt() ?? 0;
  }

  Future<void> report(int commentId, String reason, {String? note}) =>
      _client.post('$_base/$commentId/report', {
        'reason': reason,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  // ── Blocked commenters ──────────────────────────────────────────────────
  //
  // The API leaves a blocked commenter out of every page it serves this reader;
  // the live channel is shared by everyone on the article, so what arrives on
  // it is checked against this list here.
  final _blocked = <String>{};

  /// Whether the signed-in reader has blocked [authorId].
  bool isBlocked(String authorId) =>
      authorId.isNotEmpty && _blocked.contains(authorId);

  /// The commenters the reader has blocked, most recent first.
  Future<List<BlockedCommenter>> getBlocked() async {
    final data = await _client.get('$_base/blocks');
    final list = [
      for (final e in data as List)
        BlockedCommenter.fromJson(e as Map<String, dynamic>),
    ];
    _blocked
      ..clear()
      ..addAll(list.map((b) => b.userId));
    return list;
  }

  /// Reads the block list again, quietly: on a failure the last one known stays.
  Future<void> refreshBlocked() async {
    try {
      await getBlocked();
    } catch (_) {}
  }

  Future<void> block(String userId) async {
    await _client.post(
      '$_base/blocks/${Uri.encodeComponent(userId)}',
      const {},
    );
    _blocked.add(userId);
  }

  Future<void> unblock(String userId) async {
    await _client.delete('$_base/blocks/${Uri.encodeComponent(userId)}');
    _blocked.remove(userId);
  }

  // ── Counts for the button on the photograph ─────────────────────────────
  //
  // Every story on screen asks for its own count as it is built. They are
  // gathered for a frame and sent as one request, the way the API wants them:
  // it answers up to 50 ids at once, and a page of the feed is that many.
  static const _maxCountIds = 50;
  final _counts = <String, int>{};
  final _waiting = <String, List<Completer<int>>>{};
  final _changes =
      StreamController<({String articleId, int count})>.broadcast();

  /// A known count that changed: someone posted or removed a comment on a story whose count is
  /// on screen. The button beside the story listens, so it updates without a reload.
  Stream<({String articleId, int count})> get countChanges => _changes.stream;

  /// What is known of [articleId]'s count right now, or null when it has not been read yet.
  int? knownCount(String articleId) => _counts[articleId];

  /// Moves a known count by [delta] (never below zero). Does nothing for a count not yet read: it
  /// arrives complete when it is.
  void adjustCount(String articleId, int delta) {
    final known = _counts[articleId];
    if (known == null) return;
    setCount(articleId, known + delta);
  }

  final _counted = <int>{};

  /// Adds one to [articleId]'s count for the comment [commentId], once however many times it is
  /// reported: the poster's own response and the live broadcast both announce it.
  void countAdded(String articleId, int commentId) {
    if (_counted.add(commentId)) adjustCount(articleId, 1);
  }

  /// Sets [articleId]'s count and tells whoever is showing it.
  void setCount(String articleId, int count) {
    final next = count < 0 ? 0 : count;
    if (_counts[articleId] == next) return;
    _counts[articleId] = next;
    if (!_changes.isClosed) _changes.add((articleId: articleId, count: next));
  }

  /// Reads [articleId]'s count again from the server and announces it if it changed.
  Future<void> refreshCount(String articleId) async {
    final before = _counts[articleId];
    _counts.remove(articleId);
    final fresh = await countFor(articleId);
    if (fresh != before && !_changes.isClosed) {
      _changes.add((articleId: articleId, count: fresh));
    }
  }

  bool _flushScheduled = false;

  /// How many comments [articleId] has, including replies. Zero when the
  /// request fails: the button then shows no number, which is also what it
  /// shows for an article nobody has commented on.
  ///
  /// [refresh] asks again even when the count is known — after the reader has
  /// added or removed comments, so the button shows what they just did.
  Future<int> countFor(String articleId, {bool refresh = false}) {
    if (refresh) _counts.remove(articleId);
    final known = _counts[articleId];
    if (known != null) return Future.value(known);
    final completer = Completer<int>();
    _waiting.putIfAbsent(articleId, () => []).add(completer);
    // Every story built in this frame has asked by the time the microtask
    // runs, so one request covers them all — and, unlike a timer, nothing is
    // left pending when a screen goes away.
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_sendCounts);
    }
    return completer.future;
  }

  Future<void> _sendCounts() async {
    _flushScheduled = false;
    final batch = Map.of(_waiting);
    _waiting.clear();
    final ids = batch.keys.toList();
    for (var i = 0; i < ids.length; i += _maxCountIds) {
      final chunk = ids.skip(i).take(_maxCountIds).toList();
      Map<String, dynamic> data = const {};
      try {
        data =
            await _client.get(
                  '$_base/counts?ids=${chunk.map(Uri.encodeComponent).join(',')}',
                )
                as Map<String, dynamic>;
        for (final id in chunk) {
          _counts[id] = (data[id] as num?)?.toInt() ?? 0;
        }
      } catch (_) {
        // Not remembered: the next story to ask tries again.
      }
      for (final id in chunk) {
        final value = (data[id] as num?)?.toInt() ?? 0;
        for (final c in batch[id]!) {
          c.complete(value);
        }
      }
    }
  }
}

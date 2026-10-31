import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../data/comment_repository.dart';
import '../data/comments_realtime.dart';
import '../domain/comment.dart';

/// The replies loaded so far under one top-level comment.
class RepliesState {
  final List<Comment> items;
  final bool expanded;
  final bool loading;
  final bool hasMore;
  final int page;

  const RepliesState({
    this.items = const [],
    this.expanded = false,
    this.loading = false,
    this.hasMore = false,
    this.page = 0,
  });

  RepliesState copyWith({
    List<Comment>? items,
    bool? expanded,
    bool? loading,
    bool? hasMore,
    int? page,
  }) => RepliesState(
    items: items ?? this.items,
    expanded: expanded ?? this.expanded,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    page: page ?? this.page,
  );
}

class CommentsState {
  final List<Comment> items;
  final Map<int, RepliesState> replies;
  final CommentSort sort;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool isClosed;
  final bool posting;
  final int page;

  /// Set when the first page could not be loaded; the sheet offers a retry.
  final bool failed;

  /// Whom the next post answers; null when it is a new top-level comment.
  final Comment? replyingTo;

  /// A message for the reader, shown once and then cleared.
  final String? notice;

  /// Comments other people posted while this was open, held back until the reader asks for
  /// them (the "N new comments" button) so the list never jumps under their thumb.
  final List<Comment> pending;

  /// How many comments other people posted that just appeared on their own at the top, for the
  /// small "new comment" message. Cleared a few seconds after the last one.
  final int fresh;

  const CommentsState({
    this.items = const [],
    this.replies = const {},
    this.sort = CommentSort.top,
    this.loading = true,
    this.loadingMore = false,
    this.hasMore = false,
    this.isClosed = false,
    this.posting = false,
    this.page = 0,
    this.failed = false,
    this.replyingTo,
    this.notice,
    this.pending = const [],
    this.fresh = 0,
  });

  CommentsState copyWith({
    List<Comment>? items,
    Map<int, RepliesState>? replies,
    CommentSort? sort,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? isClosed,
    bool? posting,
    int? page,
    bool? failed,
    Comment? replyingTo,
    bool clearReplyingTo = false,
    String? notice,
    bool clearNotice = false,
    List<Comment>? pending,
    int? fresh,
  }) => CommentsState(
    items: items ?? this.items,
    replies: replies ?? this.replies,
    sort: sort ?? this.sort,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    hasMore: hasMore ?? this.hasMore,
    isClosed: isClosed ?? this.isClosed,
    posting: posting ?? this.posting,
    page: page ?? this.page,
    failed: failed ?? this.failed,
    replyingTo: clearReplyingTo ? null : (replyingTo ?? this.replyingTo),
    notice: clearNotice ? null : (notice ?? this.notice),
    pending: pending ?? this.pending,
    fresh: fresh ?? this.fresh,
  );
}

/// One article's comments, as the sheet shows them: the top-level comments a
/// page at a time, and under each the replies the reader has opened.
class CommentsCubit extends Cubit<CommentsState> with WidgetsBindingObserver {
  final String articleId;
  final CommentRepository _repo;

  /// Live updates, when there are any. Null in a cubit that only reads, as in most tests.
  final CommentsRealtime? _realtime;
  StreamSubscription<CommentEvent>? _eventsSub;
  StreamSubscription<void>? _reconnectedSub;
  final _random = Random();

  /// Every comment this screen has already shown, counted or posted, so that a change arriving
  /// twice — the reader's own post comes back to them as a broadcast — is applied once.
  final Set<int> _seen = {};

  /// Comments the reader deleted themselves, so their broadcast isn't applied a second time.
  final Set<int> _gone = {};

  CommentsCubit(
    this.articleId, [
    CommentRepository? repository,
    CommentsRealtime? realtime,
  ]) : _repo = repository ?? CommentRepository.shared,
       _realtime = realtime,
       super(const CommentsState());

  // ── Live updates ───────────────────────────────────────────────────────

  /// How long the "new comment" message stays.
  static const freshMessageFor = Duration(seconds: 4);

  Timer? _freshTimer;
  bool _atTop = true;

  /// Whether the reader is at the top of the list, which the sheet reports as it scrolls: a new
  /// comment appears on its own only for someone there.
  void setAtTop(bool atTop) => _atTop = atTop;

  /// Starts listening for other people's changes. Safe to call when there is no live channel.
  Future<void> startRealtime() async {
    final realtime = _realtime;
    if (realtime == null) return;
    WidgetsBinding.instance.addObserver(this);
    _eventsSub ??= realtime.events.listen(_onEvent);
    _reconnectedSub ??= realtime.reconnected.listen((_) => _catchUp());
    await realtime.start(articleId);
  }

  /// Not listening while the app is in the background — the phone would drop the socket anyway —
  /// and catching up when it returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final realtime = _realtime;
    if (realtime == null || isClosed) return;
    if (lifecycle == AppLifecycleState.paused) {
      realtime.stop();
    } else if (lifecycle == AppLifecycleState.resumed) {
      realtime.start(articleId);
      _catchUp();
    }
  }

  void _onEvent(CommentEvent event) {
    if (isClosed) return;
    switch (event) {
      case CommentAdded(:final comment):
        _onAdded(comment);
      case CommentUpdated(:final comment):
        _seen.add(comment.id);
        final shown = _find(comment.id);
        if (shown != null) {
          _replace(
            shown.copyWith(
              body: comment.body,
              isEdited: comment.isEdited,
              isPinned: comment.isPinned,
            ),
          );
        }
        // One still waiting in the holding list is brought up to date there too.
        emit(
          state.copyWith(
            pending: [
              for (final c in state.pending)
                c.id == comment.id
                    ? c.copyWith(
                        body: comment.body,
                        isEdited: comment.isEdited,
                        isPinned: comment.isPinned,
                      )
                    : c,
            ],
          ),
        );
      case CommentRemoved(:final commentId, :final parentCommentId):
        _onRemoved(commentId, parentCommentId);
      case LikesChanged(:final commentId, :final likeCount):
        final c = _find(commentId);
        if (c != null) _replace(c.copyWith(likeCount: likeCount));
      case ThreadClosedChanged(:final isClosed):
        emit(state.copyWith(isClosed: isClosed));
    }
  }

  void _onAdded(Comment comment) {
    // Already on screen — the reader's own post, or one fetched a moment ago.
    if (!_seen.add(comment.id) || _gone.contains(comment.id)) return;
    // The live channel is the same for everyone on the article; the reader's blocks are not.
    if (_repo.isBlocked(comment.authorId)) return;
    final parentId = comment.parentCommentId;
    if (parentId == null) {
      // With nothing on screen yet there is nothing to jump: show it. A reader at the top of
      // the list sees it arrive on its own, with a small message; one who has scrolled down
      // keeps their place, and the comment waits behind the "N new comments" button.
      if (state.items.isEmpty && !state.loading && !state.failed) {
        emit(state.copyWith(items: [comment]));
      } else if (_atTop &&
          state.pending.isEmpty &&
          !state.loading &&
          !state.failed) {
        emit(
          state.copyWith(
            items: [comment, ...state.items],
            fresh: state.fresh + 1,
          ),
        );
        _freshTimer?.cancel();
        _freshTimer = Timer(freshMessageFor, () {
          if (!isClosed) emit(state.copyWith(fresh: 0));
        });
      } else {
        emit(state.copyWith(pending: [comment, ...state.pending]));
      }
      return;
    }
    final root = state.items.where((c) => c.id == parentId).firstOrNull;
    if (root == null)
      return; // Not on screen (or not yet loaded): it comes with the next load.
    final replies = state.replies[parentId] ?? const RepliesState();
    emit(
      state.copyWith(
        items: [
          for (final c in state.items)
            c.id == parentId ? c.copyWith(replyCount: c.replyCount + 1) : c,
        ],
        // Added to a list the reader has open; one not loaded yet will include it when it is.
        replies: replies.page > 0
            ? {
                ...state.replies,
                parentId: replies.copyWith(items: [...replies.items, comment]),
              }
            : null,
      ),
    );
  }

  void _onRemoved(int commentId, int? parentCommentId) {
    if (!_gone.add(commentId)) return;
    emit(
      state.copyWith(
        pending: state.pending.where((c) => c.id != commentId).toList(),
      ),
    );
    if (parentCommentId == null) {
      emit(
        state.copyWith(
          items: state.items.where((c) => c.id != commentId).toList(),
        ),
      );
      return;
    }
    final replies = state.replies[parentCommentId];
    emit(
      state.copyWith(
        items: [
          for (final c in state.items)
            c.id == parentCommentId
                ? c.copyWith(replyCount: (c.replyCount - 1).clamp(0, 1 << 31))
                : c,
        ],
        replies: replies == null
            ? null
            : {
                ...state.replies,
                parentCommentId: replies.copyWith(
                  items: replies.items.where((c) => c.id != commentId).toList(),
                ),
              },
      ),
    );
  }

  /// What the reader asked for with "N new comments": the held-back ones, on top of the list.
  void showPending() {
    if (state.pending.isEmpty) return;
    final known = state.items.map((c) => c.id).toSet();
    emit(
      state.copyWith(
        items: [
          ...state.pending.where((c) => !known.contains(c.id)),
          ...state.items,
        ],
        pending: const [],
      ),
    );
  }

  /// After a lost connection or a stay in the background, changes were missed: read the first
  /// page again and fold in what's new, without a spinner or losing the reader's place. Spread
  /// over a couple of seconds so that every phone coming back at once doesn't hit the API at once.
  Future<void> _catchUp() async {
    await Future<void>.delayed(Duration(milliseconds: _random.nextInt(2000)));
    if (isClosed || state.loading) return;
    try {
      final page = await _repo.getComments(articleId, sort: state.sort);
      if (isClosed) return;
      final shown = {for (final c in state.items) c.id: c};
      final fresh = <Comment>[];
      for (final c in page.items) {
        if (_gone.contains(c.id)) continue;
        final existing = shown[c.id];
        if (existing != null) {
          _replace(
            existing.copyWith(
              body: c.body,
              likeCount: c.likeCount,
              replyCount: c.replyCount,
              isEdited: c.isEdited,
              isPinned: c.isPinned,
            ),
          );
        } else if (!state.pending.any((p) => p.id == c.id)) {
          fresh.add(c);
        }
        _seen.add(c.id);
      }
      emit(
        state.copyWith(
          pending: [...fresh, ...state.pending],
          isClosed: page.isClosed,
        ),
      );
    } catch (_) {
      // Quietly: the next change, or the next time the sheet opens, brings it up to date.
    }
  }

  @override
  Future<void> close() async {
    _freshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    await _eventsSub?.cancel();
    await _reconnectedSub?.cancel();
    await _realtime?.stop();
    return super.close();
  }

  Future<void> load({CommentSort? sort}) async {
    emit(
      state.copyWith(
        sort: sort,
        loading: true,
        failed: false,
        items: const [],
        replies: const {},
        clearReplyingTo: true,
      ),
    );
    try {
      final page = await _repo.getComments(articleId, sort: sort ?? state.sort);
      if (isClosed) return;
      // The page already leaves out whoever the reader blocked; comments arriving live don't,
      // so the list they are checked against is read fresh with each opening.
      if (TokenStorage.isAuthenticated) unawaited(_repo.refreshBlocked());
      _seen.addAll(page.items.map((c) => c.id));
      emit(
        state.copyWith(
          items: page.items,
          loading: false,
          hasMore: page.hasMore,
          isClosed: page.isClosed,
          page: 1,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, failed: true));
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repo.getComments(
        articleId,
        sort: state.sort,
        page: state.page + 1,
      );
      if (isClosed) return;
      // A comment posted meanwhile shifts the pages by one: skip what is
      // already on screen rather than show it twice.
      final known = state.items.map((c) => c.id).toSet();
      _seen.addAll(page.items.map((c) => c.id));
      emit(
        state.copyWith(
          items: [
            ...state.items,
            ...page.items.where((c) => !known.contains(c.id)),
          ],
          loadingMore: false,
          hasMore: page.hasMore,
          page: state.page + 1,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(loadingMore: false, notice: _loadFailed));
    }
  }

  // ── Replies ────────────────────────────────────────────────────────────

  Future<void> toggleReplies(Comment parent) async {
    final current = state.replies[parent.id] ?? const RepliesState();
    if (current.expanded) {
      _setReplies(parent.id, current.copyWith(expanded: false));
      return;
    }
    _setReplies(parent.id, current.copyWith(expanded: true));
    if (current.page == 0) await loadMoreReplies(parent);
  }

  Future<void> loadMoreReplies(Comment parent) async {
    final current = state.replies[parent.id] ?? const RepliesState();
    if (current.loading) return;
    _setReplies(parent.id, current.copyWith(loading: true));
    try {
      final page = await _repo.getReplies(parent.id, page: current.page + 1);
      if (isClosed) return;
      final now = state.replies[parent.id] ?? current;
      final known = now.items.map((c) => c.id).toSet();
      _seen.addAll(page.items.map((c) => c.id));
      _setReplies(
        parent.id,
        now.copyWith(
          items: [
            ...now.items,
            ...page.items.where((c) => !known.contains(c.id)),
          ],
          loading: false,
          hasMore: page.hasMore,
          page: current.page + 1,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      _setReplies(
        parent.id,
        (state.replies[parent.id] ?? current).copyWith(
          loading: false,
          expanded: current.page > 0,
        ),
      );
      emit(state.copyWith(notice: _loadFailed));
    }
  }

  void _setReplies(int parentId, RepliesState replies) =>
      emit(state.copyWith(replies: {...state.replies, parentId: replies}));

  // ── Writing ────────────────────────────────────────────────────────────

  void startReply(Comment target) => emit(state.copyWith(replyingTo: target));

  void cancelReply() => emit(state.copyWith(clearReplyingTo: true));

  /// Posts [body] as a new comment, or as a reply to [CommentsState.replyingTo].
  /// Returns whether it was posted, so the sheet knows to clear the field.
  Future<bool> post(String body) async {
    final text = body.trim();
    if (text.isEmpty || state.posting) return false;
    final target = state.replyingTo;
    emit(state.copyWith(posting: true));
    try {
      final created = await _repo.add(
        articleId,
        text,
        replyToCommentId: target?.id,
      );
      _seen.add(created.id);
      if (isClosed) return true;
      // Its broadcast may have got here first and be waiting in the holding list.
      emit(
        state.copyWith(
          pending: state.pending.where((c) => c.id != created.id).toList(),
        ),
      );
      if (target == null) {
        emit(state.copyWith(items: [created, ...state.items], posting: false));
      } else {
        final rootId = target.parentCommentId ?? target.id;
        final root = state.items.where((c) => c.id == rootId).firstOrNull;
        final replies = state.replies[rootId] ?? const RepliesState();
        emit(
          state.copyWith(
            items: [
              for (final c in state.items)
                c.id == rootId ? c.copyWith(replyCount: c.replyCount + 1) : c,
            ],
            replies: {
              ...state.replies,
              rootId: replies.copyWith(
                expanded: true,
                // The new reply goes at the end, where it belongs by time.
                // If the older ones were never loaded, the list will be
                // fetched in full when the reader opens it, and this one
                // arrives with it.
                items: replies.page == 0
                    ? replies.items
                    : [...replies.items, created],
              ),
            },
            posting: false,
            clearReplyingTo: true,
          ),
        );
        if (replies.page == 0 && root != null) await loadMoreReplies(root);
      }
      return true;
    } catch (e) {
      if (isClosed) return false;
      emit(state.copyWith(posting: false, notice: commentErrorMessage(e)));
      return false;
    }
  }

  Future<void> edit(Comment comment, String body) async {
    final text = body.trim();
    if (text.isEmpty || text == comment.body) return;
    try {
      final updated = await _repo.edit(comment.id, text);
      _replace(updated);
    } catch (e) {
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
    }
  }

  Future<void> delete(Comment comment) async {
    try {
      await _repo.delete(comment.id);
      _gone.add(comment.id);
      // The button behind the sheet counts one fewer, replies included.
      unawaited(_repo.refreshCount(articleId));
      if (isClosed) return;
      final parentId = comment.parentCommentId;
      if (parentId == null) {
        emit(
          state.copyWith(
            items: state.items.where((c) => c.id != comment.id).toList(),
          ),
        );
      } else {
        final replies = state.replies[parentId];
        emit(
          state.copyWith(
            items: [
              for (final c in state.items)
                c.id == parentId
                    ? c.copyWith(
                        replyCount: (c.replyCount - 1).clamp(0, 1 << 31),
                      )
                    : c,
            ],
            replies: replies == null
                ? null
                : {
                    ...state.replies,
                    parentId: replies.copyWith(
                      items: replies.items
                          .where((c) => c.id != comment.id)
                          .toList(),
                    ),
                  },
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
    }
  }

  /// Flips the like at once and settles on the API's count when it answers; if
  /// the request fails the heart goes back. Liking takes back a dislike.
  Future<void> toggleLike(Comment comment) async {
    final liked = !comment.likedByMe;
    _replace(
      comment.copyWith(
        likedByMe: liked,
        dislikedByMe: liked ? false : null,
        likeCount: (comment.likeCount + (liked ? 1 : -1)).clamp(0, 1 << 31),
      ),
    );
    try {
      final count = await _repo.setLiked(comment.id, liked);
      final now = _find(comment.id);
      if (now != null && !isClosed) _replace(now.copyWith(likeCount: count));
    } catch (e) {
      _revert(comment);
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
    }
  }

  /// Flips the dislike at once; disliking takes back a like. The tally is not
  /// shown, so only the reader's own state changes on screen.
  Future<void> toggleDislike(Comment comment) async {
    final disliked = !comment.dislikedByMe;
    _replace(
      comment.copyWith(
        dislikedByMe: disliked,
        likedByMe: disliked ? false : null,
        likeCount: disliked && comment.likedByMe
            ? (comment.likeCount - 1).clamp(0, 1 << 31)
            : null,
      ),
    );
    try {
      final count = await _repo.setDisliked(comment.id, disliked);
      final now = _find(comment.id);
      if (now != null && !isClosed) _replace(now.copyWith(likeCount: count));
    } catch (e) {
      _revert(comment);
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
    }
  }

  /// Puts a comment's reactions back as they were before a failed request.
  void _revert(Comment before) {
    if (isClosed) return;
    final now = _find(before.id);
    if (now == null) return;
    _replace(
      now.copyWith(
        likedByMe: before.likedByMe,
        dislikedByMe: before.dislikedByMe,
        likeCount: before.likeCount,
      ),
    );
  }

  Future<void> report(Comment comment, String reason) async {
    try {
      await _repo.report(comment.id, reason);
      if (!isClosed) {
        emit(state.copyWith(notice: 'Thanks — we’ll take a look.'));
      }
    } catch (e) {
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
    }
  }

  /// Blocks [comment]'s author for this reader: everything of theirs on screen goes at once, and
  /// nothing more of theirs arrives live. Their replies under other comments go too, and the
  /// counts under those comments drop with them.
  Future<void> block(Comment comment) async {
    final author = comment.authorId;
    if (author.isEmpty) return;
    try {
      await _repo.block(author);
    } catch (e) {
      if (!isClosed) emit(state.copyWith(notice: commentErrorMessage(e)));
      return;
    }
    if (isClosed) return;
    bool byThem(Comment c) => c.authorId == author;
    final dropped = <int, int>{};
    final replies = <int, RepliesState>{
      for (final e in state.replies.entries)
        e.key: e.value.copyWith(
          items: e.value.items.where((c) {
            if (!byThem(c)) return true;
            dropped[e.key] = (dropped[e.key] ?? 0) + 1;
            return false;
          }).toList(),
        ),
    };
    emit(
      state.copyWith(
        items: [
          for (final c in state.items)
            if (!byThem(c))
              dropped.containsKey(c.id)
                  ? c.copyWith(
                      replyCount: (c.replyCount - dropped[c.id]!).clamp(
                        0,
                        1 << 31,
                      ),
                    )
                  : c,
        ],
        pending: state.pending.where((c) => !byThem(c)).toList(),
        replies: replies,
        clearReplyingTo: state.replyingTo != null && byThem(state.replyingTo!),
        notice: 'Blocked. You won’t see their comments.',
      ),
    );
  }

  void clearNotice() => emit(state.copyWith(clearNotice: true));

  // ── Helpers ────────────────────────────────────────────────────────────

  Comment? _find(int id) {
    for (final c in state.items) {
      if (c.id == id) return c;
    }
    for (final r in state.replies.values) {
      for (final c in r.items) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  /// Swaps [updated] in wherever the comment is on screen.
  void _replace(Comment updated) {
    if (isClosed) return;
    emit(
      state.copyWith(
        items: [for (final c in state.items) c.id == updated.id ? updated : c],
        replies: {
          for (final e in state.replies.entries)
            e.key: e.value.copyWith(
              items: [
                for (final c in e.value.items) c.id == updated.id ? updated : c,
              ],
            ),
        },
      ),
    );
  }

  static const _loadFailed = 'Couldn’t load comments. Check your connection.';
}

/// What to tell the reader about a failed request. The API's own words are
/// used when it gave a reason worth showing (a closed article, a blank comment).
String commentErrorMessage(Object error) {
  if (error is ApiException) {
    if (error.statusCode == 429) {
      return 'You’re commenting too fast. Try again in a minute.';
    }
    if (error.statusCode == 401) return 'Please sign in again to comment.';
    if (error.statusCode == 403) return 'You can’t do that.';
    if (error.statusCode == 404) return 'That comment is no longer there.';
    final reason = RegExp(
      r'"errors"\s*:\s*\{[^\[]*\[\s*"([^"]+)"',
    ).firstMatch(error.body)?.group(1);
    if (reason != null) return reason;
  }
  return 'Something went wrong. Please try again.';
}

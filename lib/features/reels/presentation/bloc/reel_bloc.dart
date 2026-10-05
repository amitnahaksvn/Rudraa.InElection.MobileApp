import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/theme_storage.dart';
import '../../../news/data/repositories/news_interaction_repository.dart';
import '../../../news/data/repositories/news_repository.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/domain/news_clusterer.dart';
import '../../domain/entities/news_card.dart';
import '../../domain/entities/reel_card.dart';
import 'reel_event.dart';
import 'reel_state.dart';

class ReelBloc extends Bloc<ReelEvent, ReelState> {
  final NewsRepository _newsRepo;
  final NewsInteractionRepository _interactionRepo;

  // How many articles to fetch per page, and how close to the end of the feed
  // (in cards) the user must get before the next page is prefetched. The
  // threshold is generous so the next batch is almost always ready before the
  // user reaches the last card — the feed should never bottom out.
  static const int _pageSize = 20;
  static const int _prefetchThreshold = 8;
  // A single "load more" may need several fetches before a *new* story surfaces
  // (a page can be all duplicates of stories already shown) — cap the retries.
  static const int _maxLoadMoreFetches = 4;

  // Collapses the raw feed into distinct stories (see [NewsClusterer]).
  NewsClusterer _clusterer = NewsClusterer();

  // Cursor pagination bookkeeping for the news feed.
  String? _cursor;
  bool _hasMore = true;
  bool _loadingMore = false;

  /// True while a full reload is in flight, so repeated Home taps don't stack up
  /// reloads on top of each other.
  bool _refreshing = false;

  /// Incremented by every reload. Bloc's default event transformer runs handlers
  /// concurrently, so without this a reload and an in-flight "load more" — or two
  /// reloads — race on [_clusterer] and [_cursor]: a page fetched against a
  /// superseded cursor gets appended to the rebuilt feed, which surfaces as
  /// repeated stories. Async work captures the generation it started in and drops
  /// its result if that's no longer current.
  int _generation = 0;

  List<ReelCard> _cardsFromStories() => _clusterer.stories
      .map((s) => NewsCard(s.primary, related: s.related))
      .toList(growable: false);

  ReelBloc(this._newsRepo, this._interactionRepo)
    : super(
        ReelState.initial(
          const [],
        ).copyWith(isDark: ThemeStorage.isDark, themeMode: ThemeStorage.mode),
      ) {
    on<ReelPageChanged>(_onPageChanged);
    on<ReelThemeToggled>(_onThemeToggled);
    on<ReelThemeModeChanged>((event, emit) => _setTheme(event.mode, emit));
    on<ReelLikeToggled>(_onLikeToggled);
    on<ReelSaveToggled>(_onSaveToggled);
    on<ReelPollVoted>(_onPollVoted);
    on<ReelRevealToggled>(_onRevealToggled);
    on<ReelSentimentReacted>(_onSentimentReacted);
    on<ReelBottomNavTapped>(_onBottomNavTapped);
    on<ReelPostAdded>(_onPostAdded);
    on<ReelNewsRequested>(_onNewsRequested);
    on<ReelNewsLoadMore>(_onNewsLoadMore);
    on<ReelInteractionsRequested>(_onInteractionsRequested);
    on<ReelHomeReselected>(_onHomeReselected);
    on<ReelArticleDropped>(_onArticleDropped);
    on<ReelInteractionErrorCleared>(_onInteractionErrorCleared);
    TokenStorage.changes.addListener(_accountChanged);
    add(const ReelNewsRequested());
    add(const ReelInteractionsRequested());
  }

  void _accountChanged() {
    if (!isClosed) add(const ReelInteractionsRequested());
  }

  @override
  Future<void> close() {
    TokenStorage.changes.removeListener(_accountChanged);
    return super.close();
  }

  /// Pulls the user's existing likes/bookmarks so the feed's icons are correct
  /// from the first frame. Failure is silent and non-blocking: an unauthenticated
  /// or offline user still gets the feed, just with everything drawn un-liked.
  Future<void> _onInteractionsRequested(
    ReelInteractionsRequested event,
    Emitter<ReelState> emit,
  ) async {
    // Compared by account, not token: a renewed token is the same account.
    final account = TokenStorage.accountId;
    if (!TokenStorage.isAuthenticated) {
      emit(state.copyWith(liked: {}, saved: {}));
      return;
    }
    try {
      final s = await _interactionRepo.getState();
      if (account != TokenStorage.accountId) return;
      emit(state.copyWith(liked: s.liked, saved: s.saved));
    } catch (_) {
      // Reading stays available when account state cannot be fetched.
    }
    if (account != TokenStorage.accountId) return;
    final article = event.pendingArticle;
    if (article != null) {
      // A guest's intent is to add, even if this account already saved/liked it.
      if (event.save && !state.isSaved(article.id)) {
        await _onSaveToggled(ReelSaveToggled(article), emit);
      } else if (!event.save && !state.isLiked(article.id)) {
        await _onLikeToggled(ReelLikeToggled(article), emit);
      }
    }
  }

  /// Home means "latest news", so it reloads rather than restoring a position.
  ///
  /// The reload is announced but not acted on here. Putting the pager back to
  /// the first story at this point showed the reader the *old* first story for
  /// as long as the fetch took, and then swapped the whole feed underneath it.
  /// The feed is replaced and repositioned in one move, when the new page
  /// actually arrives; all this does is turn the progress hairline on.
  void _onHomeReselected(ReelHomeReselected event, Emitter<ReelState> emit) {
    emit(state.copyWith(activeNavTab: 0, refreshing: true));
    add(const ReelNewsRequested());
  }

  /// Takes a story out of the feed without disturbing the reader's place in it.
  ///
  /// No new feed token: this is a removal, not a reload, so the pager keeps its
  /// controller and the reader stays on the page they are looking at — which,
  /// the dropped story having been that page, is now the next story.
  void _onArticleDropped(ReelArticleDropped event, Emitter<ReelState> emit) {
    if (!state.cards.any((card) => card.id == event.articleId)) return;
    _clusterer.remove(event.articleId);
    emit(state.copyWith(cards: _cardsFromStories()));
  }

  void _onInteractionErrorCleared(
    ReelInteractionErrorCleared event,
    Emitter<ReelState> emit,
  ) {
    emit(state.copyWith(clearInteractionError: true));
  }

  Future<void> _onNewsRequested(
    ReelNewsRequested event,
    Emitter<ReelState> emit,
  ) async {
    // Already reloading — the user's intent is being served, and starting a
    // second reload would only churn the feed. The reload in flight will still
    // reposition the feed when it lands, because that happens on its token.
    if (_refreshing) return;
    _refreshing = true;
    final generation = ++_generation;

    // `loading` empties the screen, so it is only for the first load. A reload
    // over a feed the reader is already looking at keeps that feed on screen
    // and reports itself as `refreshing`.
    emit(
      state.copyWith(
        loading: state.cards.isEmpty,
        refreshing: true,
        loadFailed: false,
      ),
    );
    try {
      var page = await _firstPage();
      if (generation != _generation) return;
      final seenCursors = <String>{};
      while (page.items.every((a) => a.impact == ArticleImpact.low) &&
          page.nextCursor != null &&
          seenCursors.length < _maxLoadMoreFetches &&
          seenCursors.add(page.nextCursor!)) {
        page = await _newsRepo.getFeed(
          before: page.nextCursor,
          limit: _pageSize,
        );
        if (generation != _generation) return;
      }
      if (generation != _generation) return;

      // The clusterer is replaced only once the new first page is actually in
      // hand. Swapping it before the await would let a "load more" still in
      // flight write its (older) page into the freshly rebuilt feed.
      final clusterer = NewsClusterer();
      clusterer.addAll(page.items.where((a) => a.impact != ArticleImpact.low));
      _clusterer = clusterer;
      _cursor = page.nextCursor;
      _hasMore = page.hasMore;

      emit(
        state.copyWith(
          cards: _cardsFromStories(),
          activeIndex: 0,
          loading: false,
          refreshing: false,
          // Replaced wholesale, so the feed page builds a fresh pager and
          // cross-fades to it rather than scrolling the old one back.
          feedToken: state.feedToken + 1,
          hasMore: _hasMore,
          loadingMore: false,
        ),
      );
      // Eagerly pull a second page so there's a buffer of stories ready before
      // the user reaches the end of the first one.
      add(const ReelNewsLoadMore());
    } catch (_) {
      if (generation == _generation) {
        // A failed *re*load leaves the stories already on screen alone and says
        // so; only a failed first load has an empty screen to explain.
        emit(
          state.copyWith(
            loading: false,
            refreshing: false,
            loadFailed: state.cards.isEmpty,
            interactionError: state.cards.isEmpty
                ? null
                : 'The feed couldn’t refresh. Check your connection.',
          ),
        );
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  /// The feed's first page, asked for once more if the first attempt fails.
  /// A dropped connection or a server that was still waking usually answers
  /// the second time, and one quiet retry beats telling the reader the feed
  /// couldn't refresh.
  Future<NewsFeedPage> _firstPage() async {
    try {
      return await _newsRepo.getFeed(limit: _pageSize);
    } catch (_) {
      return _newsRepo.getFeed(limit: _pageSize);
    }
  }

  Future<void> _onNewsLoadMore(
    ReelNewsLoadMore event,
    Emitter<ReelState> emit,
  ) async {
    if (_loadingMore || _refreshing || !_hasMore || _cursor == null) return;
    _loadingMore = true;
    emit(state.copyWith(loadingMore: true));
    final generation = _generation;
    try {
      // Keep fetching until at least one new story surfaces (a page can be all
      // duplicates of stories already in the feed) or we hit the retry cap.
      final before = _clusterer.storyCount;
      var fetches = 0;
      while (_hasMore && _cursor != null && fetches < _maxLoadMoreFetches) {
        fetches++;
        final page = await _newsRepo.getFeed(before: _cursor, limit: _pageSize);
        // A reload landed while this was in flight; this page belongs to a feed
        // that no longer exists. Appending it would duplicate stories.
        if (generation != _generation) return;
        _cursor = page.nextCursor;
        _hasMore = page.hasMore;
        _clusterer.addAll(
          page.items.where((a) => a.impact != ArticleImpact.low),
        );
        if (_clusterer.storyCount > before) break;
      }
      emit(
        state.copyWith(
          cards: _cardsFromStories(),
          hasMore: _hasMore,
          loadingMore: false,
        ),
      );
    } catch (_) {
      if (generation == _generation) {
        emit(
          state.copyWith(
            loadingMore: false,
            interactionError:
                'More stories couldn’t load. Tap Load more stories to retry.',
          ),
        );
      }
    } finally {
      _loadingMore = false;
    }
  }

  void _onPageChanged(ReelPageChanged event, Emitter<ReelState> emit) {
    emit(state.copyWith(activeIndex: event.index));
    if (event.index >= state.cards.length - _prefetchThreshold) {
      add(const ReelNewsLoadMore());
    }
  }

  Future<void> _onThemeToggled(
    ReelThemeToggled event,
    Emitter<ReelState> emit,
  ) async {
    await _setTheme(state.isDark ? ThemeMode.light : ThemeMode.dark, emit);
  }

  Future<void> _setTheme(ThemeMode mode, Emitter<ReelState> emit) async {
    emit(state.copyWith(isDark: mode == ThemeMode.dark, themeMode: mode));
    try {
      await ThemeStorage.setMode(mode);
    } catch (_) {
      if (!emit.isDone) {
        emit(
          state.copyWith(
            interactionError:
                'Theme changed for this session, but the preference could not be saved.',
          ),
        );
      }
    }
  }

  Future<void> _onLikeToggled(
    ReelLikeToggled event,
    Emitter<ReelState> emit,
  ) async {
    await _toggleInteraction(
      emit,
      article: event.article,
      read: () => state.liked,
      apply: (set) => state.copyWith(liked: set),
      persist: _interactionRepo.setLiked,
      failureMessage: "Couldn't save your like. Check your connection.",
    );
  }

  Future<void> _onSaveToggled(
    ReelSaveToggled event,
    Emitter<ReelState> emit,
  ) async {
    await _toggleInteraction(
      emit,
      article: event.article,
      read: () => state.saved,
      apply: (set) => state.copyWith(saved: set),
      persist: _interactionRepo.setSaved,
      failureMessage: "Couldn't save that bookmark. Check your connection.",
    );
  }

  /// Flips a like/bookmark optimistically, then persists it.
  ///
  /// The icon updates immediately so the tap feels instant, and is put back if
  /// the write fails — otherwise a failed save (expired token, no network) leaves
  /// the user looking at a filled bookmark the server never stored, which then
  /// silently vanishes on next launch.
  ///
  /// [read] is a callback rather than a value so the revert works off whatever
  /// the set contains *now*: other toggles can land while this request is in
  /// flight, and reverting to a snapshot taken before the await would discard
  /// them.
  Future<void> _toggleInteraction(
    Emitter<ReelState> emit, {
    required NewsArticle article,
    required Set<String> Function() read,
    required ReelState Function(Set<String>) apply,
    required Future<void> Function(NewsArticle, bool) persist,
    required String failureMessage,
  }) async {
    final account = TokenStorage.accountId;
    if (TokenStorage.token == null) return;
    final wasOn = read().contains(article.id);

    emit(apply(_withMembership(read(), article.id, !wasOn)));

    try {
      await persist(article, !wasOn);
    } catch (error) {
      if (error is ApiException && error.statusCode == 401) {
        emit(
          state.copyWith(
            liked: {},
            saved: {},
            interactionError:
                'Your session has expired. Sign in again to save or like articles.',
          ),
        );
        return;
      }
      if (account != TokenStorage.accountId) return;
      emit(
        apply(
          _withMembership(read(), article.id, wasOn),
        ).copyWith(interactionError: failureMessage),
      );
    }
  }

  static Set<String> _withMembership(Set<String> set, String id, bool present) {
    final next = Set<String>.from(set);
    if (present) {
      next.add(id);
    } else {
      next.remove(id);
    }
    return next;
  }

  void _onPollVoted(ReelPollVoted event, Emitter<ReelState> emit) {
    if (state.pollVotes.containsKey(event.cardId)) return;
    final updated = Map<String, String>.from(state.pollVotes);
    updated[event.cardId] = event.lean;
    emit(state.copyWith(pollVotes: updated));
  }

  void _onRevealToggled(ReelRevealToggled event, Emitter<ReelState> emit) {
    final updated = Set<String>.from(state.revealed);
    if (updated.contains(event.cardId)) {
      updated.remove(event.cardId);
    } else {
      updated.add(event.cardId);
    }
    emit(state.copyWith(revealed: updated));
  }

  void _onSentimentReacted(
    ReelSentimentReacted event,
    Emitter<ReelState> emit,
  ) {
    final updated = Map<String, int>.from(state.sentimentReacts);
    updated[event.cardId] = event.emojiIndex;
    emit(state.copyWith(sentimentReacts: updated));
  }

  void _onBottomNavTapped(ReelBottomNavTapped event, Emitter<ReelState> emit) {
    emit(state.copyWith(activeNavTab: event.tabIndex));
  }

  void _onPostAdded(ReelPostAdded event, Emitter<ReelState> emit) {
    final updated = [event.card, ...state.cards];
    emit(state.copyWith(cards: updated, activeIndex: 0));
  }
}

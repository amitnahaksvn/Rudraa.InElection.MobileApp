import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import '../../../../core/analytics/analytics.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/config/feature_flags.dart';
import '../../../../core/storage/offline_feed_cache.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/theme_storage.dart';
import '../../../news/data/repositories/news_interaction_repository.dart';
import '../../../news/data/repositories/news_repository.dart';
import '../../../news/data/story_follows.dart';
import '../../../news/domain/entities/feed_tab.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/domain/news_clusterer.dart';
import '../../../news/presentation/photo_prefetch.dart';
import '../../../vitals/data/vitals_repository.dart';
import '../../domain/entities/news_card.dart';
import '../../domain/entities/reel_card.dart';
import 'reel_event.dart';
import 'reel_state.dart';
import '../../../news/data/around_you.dart';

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

  /// How long a story's like total is trusted before swiping to it asks again.
  /// Totals only ever reflected the moment its page loaded, so another
  /// reader's like never showed up until the whole feed was reloaded.
  static const Duration _countsFreshFor = Duration(seconds: 30);

  /// How long after the reader's own like or dislike a fetched total is not
  /// allowed to replace the one on screen. The API shares totals for up to
  /// 15 seconds, so a total read just after a reaction can predate it and
  /// would take the reader's own like back off the count.
  static const Duration _ownReactionSettles = Duration(seconds: 20);

  /// When each story's totals were last asked for.
  final Map<String, DateTime> _countsAskedAt = {};

  /// When the reader last liked or disliked each story.
  final Map<String, DateTime> _reactedAt = {};

  /// The clock, swappable in tests.
  final DateTime Function() _now;

  /// Whether the API has been seen publishing dislike totals. Decides whether
  /// an article with no totals yet starts its dislike count at zero or keeps
  /// it hidden when the reader reacts to it.
  bool _dislikesPublished = false;

  /// The tabs the reader has left, each as it stood, so that coming back to
  /// one puts them where they were instead of at its first story again.
  final Map<FeedTab, _LeftTab> _leftTabs = {};

  /// Tabs whose first page is being fetched ahead of the reader opening them.
  final Set<FeedTab> _warming = {};

  /// The story a tapped alert or link opened, shown first in For You until the
  /// feed is next reloaded.
  NewsArticle? _pinned;

  /// The article a [ReelArticleOpened] is still fetching.
  String? _opening;

  List<ReelCard> _cardsFromStories() {
    final pinned = _pinned;
    return [
      if (pinned != null) NewsCard(pinned),
      for (final s in _clusterer.stories)
        if (s.primary.id != pinned?.id) NewsCard(s.primary, related: s.related),
    ];
  }

  ReelBloc(this._newsRepo, this._interactionRepo, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(
        ReelState.initial(
          const [],
        ).copyWith(isDark: ThemeStorage.isDark, themeMode: ThemeStorage.mode),
      ) {
    on<ReelPageChanged>(_onPageChanged);
    on<ReelThemeToggled>(_onThemeToggled);
    on<ReelThemeModeChanged>((event, emit) => _setTheme(event.mode, emit));
    on<ReelLikeToggled>(_onLikeToggled);
    on<ReelDislikeToggled>(_onDislikeToggled);
    on<ReelCountsRequested>(_onCountsRequested);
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
    on<ReelResumed>(_onResumed);
    on<ReelInteractionErrorCleared>(_onInteractionErrorCleared);
    on<ReelFeedTabChanged>(_onFeedTabChanged);
    on<ReelLeftTabsExpired>((event, emit) => _leftTabs.clear());
    on<ReelArticleOpened>(_onArticleOpened);
    StoryFollows.follows.addListener(_followsChanged);
    AroundYou.choices.addListener(_stateChanged);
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
    StoryFollows.follows.removeListener(_followsChanged);
    AroundYou.choices.removeListener(_stateChanged);
    return super.close();
  }

  /// Pulls the user's existing likes/dislikes/bookmarks so the feed's icons are
  /// correct from the first frame. Failure is silent and non-blocking: an
  /// unauthenticated or offline user still gets the feed, just with everything
  /// drawn un-liked.
  Future<void> _onInteractionsRequested(
    ReelInteractionsRequested event,
    Emitter<ReelState> emit,
  ) async {
    // Compared by account, not token: a renewed token is the same account.
    final account = TokenStorage.accountId;
    if (!TokenStorage.isAuthenticated) {
      emit(state.copyWith(liked: {}, disliked: {}, saved: {}));
      return;
    }
    try {
      final s = await _interactionRepo.getState();
      if (account != TokenStorage.accountId) return;
      emit(
        state.copyWith(liked: s.liked, disliked: s.disliked, saved: s.saved),
      );
    } catch (_) {
      // Reading stays available when account state cannot be fetched.
    }
    if (account != TokenStorage.accountId) return;
    final article = event.pendingArticle;
    if (article != null) {
      // A guest's intent is to add, even if this account already saved/liked it.
      if (event.save) {
        if (!state.isSaved(article.id)) {
          await _onSaveToggled(ReelSaveToggled(article), emit);
        }
      } else if (event.dislike) {
        if (!state.isDisliked(article.id)) {
          await _onDislikeToggled(ReelDislikeToggled(article), emit);
        }
      } else if (!state.isLiked(article.id)) {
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
    // A page of its own has no feed to reload.
    if (!state.feedTab.isFeed) {
      emit(state.copyWith(activeNavTab: 0));
      return;
    }
    emit(state.copyWith(activeNavTab: 0, refreshing: true));
    add(const ReelNewsRequested());
    // A reload is the reader asking for the latest, which includes what they
    // liked on another device since this one last looked.
    add(const ReelInteractionsRequested());
  }

  /// Back in the foreground: this account's likes may have been changed on
  /// another device, and other readers may have liked the stories in view.
  void _onResumed(ReelResumed event, Emitter<ReelState> emit) {
    _warmTabs();
    add(const ReelInteractionsRequested());
    _requestCounts(_aroundActive(), force: true);
  }

  /// The story on screen and its neighbours either side — the ones whose
  /// totals the reader can see now or after one swipe.
  Iterable<ReelCard> _aroundActive() {
    final cards = state.cards;
    if (cards.isEmpty) return const [];
    final from = (state.activeIndex - 1).clamp(0, cards.length - 1);
    final to = (state.activeIndex + 1).clamp(0, cards.length - 1);
    return cards.sublist(from, to + 1);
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
    if (_refreshing || !state.feedTab.isFeed) return;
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
      final page = await _freshPage(generation);
      if (page == null) return;
      // A reload is the latest news: an opened story has had its turn first.
      _pinned = null;
      _replaceFeed(page);
      final cacheScope = state.feedTab == FeedTab.aroundYou
          ? AroundYou.state.value
          : null;
      unawaited(
        OfflineFeedCache.save(state.feedTab, page.items, scope: cacheScope),
      );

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
      _requestCounts(state.cards);
      // Eagerly pull a second page so there's a buffer of stories ready before
      // the user reaches the end of the first one.
      add(const ReelNewsLoadMore());
      _warmTabs();
    } catch (_) {
      if (generation == _generation) {
        // When the reader launches offline (empty screen), show the last
        // cached snapshot for this tab instead of a dead error page.
        if (state.cards.isEmpty && FeatureFlags.current.value.offlineFeed) {
          final cacheScope = state.feedTab == FeedTab.aroundYou
              ? AroundYou.state.value
              : null;
          final cached = await OfflineFeedCache.load(
            state.feedTab,
            scope: cacheScope,
          );
          if (generation == _generation &&
              cached != null &&
              cached.items.isNotEmpty) {
            _pinned = null;
            _replaceFeed(NewsFeedPage(items: cached.items));
            emit(
              state.copyWith(
                cards: _cardsFromStories(),
                activeIndex: 0,
                loading: false,
                refreshing: false,
                loadFailed: false,
                hasMore: false,
                feedToken: state.feedToken + 1,
                interactionError: tr('Offline — showing saved stories.'),
              ),
            );
            return;
          }
        }
        // A failed *re*load leaves the stories already on screen alone and says
        // so; only a failed first load has an empty screen to explain.
        emit(
          state.copyWith(
            loading: false,
            refreshing: false,
            loadFailed: state.cards.isEmpty,
            interactionError: state.cards.isEmpty
                ? null
                : tr('The feed couldn’t refresh. Check your connection.'),
          ),
        );
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  /// The tab's first page with a story in it, or null once [generation] has
  /// been superseded.
  Future<NewsFeedPage?> _freshPage(int generation) async {
    var page = await _firstPage();
    final seenCursors = <String>{};
    while (page.items.every((a) => a.impact == ArticleImpact.low) &&
        page.nextCursor != null &&
        seenCursors.length < _maxLoadMoreFetches &&
        seenCursors.add(page.nextCursor!)) {
      if (generation != _generation) return null;
      page = await _page(before: page.nextCursor);
    }
    return generation == _generation ? page : null;
  }

  /// Rebuilds the feed from [page].
  ///
  /// The clusterer is replaced only once the new first page is actually in
  /// hand. Swapping it before the await would let a "load more" still in
  /// flight write its (older) page into the freshly rebuilt feed.
  void _replaceFeed(NewsFeedPage page) {
    final clusterer = NewsClusterer();
    clusterer.addAll(page.items.where((a) => a.impact != ArticleImpact.low));
    _clusterer = clusterer;
    _cursor = page.nextCursor;
    _hasMore = page.hasMore;
  }

  /// Shows [ReelArticleOpened.articleId] as the first story of a fresh For
  /// You.
  ///
  /// The story and the feed are fetched side by side. The story shows the
  /// moment it arrives, and the feed then fills in under it on the same pager,
  /// so a reader already on it is not moved. A story that can't be had (it was
  /// withdrawn, or the connection dropped) still leaves the reader on the
  /// feed, told why.
  Future<void> _onArticleOpened(
    ReelArticleOpened event,
    Emitter<ReelState> emit,
  ) async {
    final id = event.articleId;
    // iOS hands a launch link over twice, and an alert can be tapped again
    // while its story is still the one on screen.
    if (_opening == id ||
        (_pinned?.id == id &&
            state.feedTab == FeedTab.forYou &&
            state.activeIndex == 0)) {
      return;
    }
    _leaveTab();
    // For You is replaced, not kept for later.
    _leftTabs.remove(FeedTab.forYou);
    final generation = ++_generation;
    // Holds off any other reload (a resume, a Home tap) until this one lands.
    _refreshing = true;
    _loadingMore = false;
    _opening = id;
    _clusterer = NewsClusterer();
    _cursor = null;
    _hasMore = true;
    _pinned = null;
    emit(
      state.copyWith(
        feedTab: FeedTab.forYou,
        cards: const [],
        activeIndex: 0,
        loading: true,
        refreshing: true,
        loadFailed: false,
        hasMore: true,
        loadingMore: false,
        feedToken: state.feedToken + 1,
      ),
    );
    // Caught here so a failure while the story is awaited is not unhandled.
    final page = _freshPage(
      generation,
    ).then<NewsFeedPage?>((page) => page, onError: (Object _) => null);
    NewsArticle? article;
    try {
      article = await _newsRepo.getArticle(id);
    } catch (_) {}
    if (generation != _generation) return;
    if (article != null) {
      _pinned = article;
      emit(state.copyWith(cards: _cardsFromStories(), loading: false));
      _requestCounts(state.cards);
    }
    final first = await page;
    if (generation != _generation) return;
    _opening = null;
    _refreshing = false;
    if (first == null) {
      _hasMore = false;
      emit(
        state.copyWith(
          loading: false,
          refreshing: false,
          loadFailed: state.cards.isEmpty,
          hasMore: false,
          interactionError: state.cards.isEmpty
              ? null
              : tr('The feed couldn’t load. Check your connection.'),
        ),
      );
      return;
    }
    _replaceFeed(first);
    final known = state.cards.map((c) => c.id).toSet();
    emit(
      state.copyWith(
        cards: _cardsFromStories(),
        loading: false,
        refreshing: false,
        hasMore: _hasMore,
        interactionError: article == null
            ? tr('That story isn’t available any more.')
            : null,
      ),
    );
    _requestCounts(state.cards.where((c) => !known.contains(c.id)));
    add(const ReelNewsLoadMore());
  }

  /// The feed's first page, asked for once more if the first attempt fails.
  /// A dropped connection or a server that was still waking usually answers
  /// the second time, and one quiet retry beats telling the reader the feed
  /// couldn't refresh.
  Future<NewsFeedPage> _firstPage() async {
    try {
      return await _page();
    } catch (_) {
      return _page();
    }
  }

  /// The Following tab is the followed stories: when they change (a follow,
  /// an unfollow, signing in or out) it is reloaded, now if it is on screen,
  /// otherwise when the reader next opens it.
  void _followsChanged() {
    if (isClosed) return;
    if (state.feedTab == FeedTab.following) {
      add(const ReelNewsRequested());
    } else {
      _leftTabs.remove(FeedTab.following);
    }
  }

  /// Around You is one state's stories: when the reader picks another it is
  /// reloaded, now if it is on screen, otherwise when they next open it.
  void _stateChanged() {
    if (isClosed) return;
    if (state.feedTab == FeedTab.aroundYou) {
      add(const ReelNewsRequested());
    } else {
      _leftTabs.remove(FeedTab.aroundYou);
    }
  }

  /// A page of the tab on screen, after [before].
  Future<NewsFeedPage> _page({String? before}) => _newsRepo.getFeed(
    before: before,
    limit: _pageSize,
    tab: state.feedTab,
    following: StoryFollows.follows.value.keys,
  );

  /// Shows [ReelFeedTabChanged.tab]. A tab the reader has already opened comes
  /// back as they left it — the same stories, the same story on screen, no
  /// fetch. Otherwise the screen empties to its spinner and the tab's first
  /// page loads, as on first launch, so a story from the old tab is never left
  /// showing under the new tab's name.
  Future<void> _onFeedTabChanged(
    ReelFeedTabChanged event,
    Emitter<ReelState> emit,
  ) async {
    if (event.tab == state.feedTab) {
      add(const ReelHomeReselected());
      return;
    }
    // Drops whatever the old tab still had in flight. A reload or a page of
    // "load more" it was waiting on would have changed what is kept below
    // only after the await, so what is kept is consistent.
    _generation++;
    _refreshing = false;
    _loadingMore = false;
    _opening = null;
    _leaveTab();
    if (!event.tab.isFeed) {
      _cursor = null;
      _hasMore = false;
      _pinned = null;
      emit(
        state.copyWith(
          feedTab: event.tab,
          cards: const [],
          activeIndex: 0,
          loading: false,
          refreshing: false,
          loadFailed: false,
          hasMore: false,
          loadingMore: false,
          feedToken: state.feedToken + 1,
        ),
      );
      return;
    }
    final left = _leftTabs.remove(event.tab);
    if (left != null) {
      _clusterer = left.clusterer;
      _cursor = left.cursor;
      _hasMore = left.hasMore;
      _pinned = left.pinned;
      emit(
        state.copyWith(
          feedTab: event.tab,
          cards: left.cards,
          activeIndex: left.activeIndex,
          loading: false,
          refreshing: false,
          loadFailed: false,
          hasMore: left.hasMore,
          loadingMore: false,
          // A pager of its own, opened at the story the reader left.
          feedToken: state.feedToken + 1,
        ),
      );
      // Totals may have moved while the reader was away; the ones still fresh
      // are not asked for again.
      _requestCounts(_aroundActive());
      return;
    }
    _clusterer = NewsClusterer();
    _cursor = null;
    _hasMore = true;
    _pinned = null;
    emit(
      state.copyWith(
        feedTab: event.tab,
        cards: const [],
        activeIndex: 0,
        loading: true,
        loadFailed: false,
        hasMore: true,
        feedToken: state.feedToken + 1,
      ),
    );
    add(const ReelNewsRequested());
  }

  /// The first story of [tab] when the tab is already fetched and waiting, so
  /// the screen can have its photo decoded before the switch is made.
  NewsArticle? readyFirstStory(FeedTab tab) {
    final left = _leftTabs[tab];
    if (left == null || left.cards.isEmpty) return null;
    final card = left.cards[left.activeIndex.clamp(0, left.cards.length - 1)];
    return card is NewsCard ? card.article : null;
  }

  /// Fetches the first page of the other tabs in the background, with the
  /// photos of their first stories, so that opening one is a swap to a feed
  /// already in hand rather than a spinner and then photos arriving one by
  /// one. A failure is ignored: the tab then loads when it is opened, as before.
  Future<void> _warmTabs() async {
    // Vitals too, once the reader has shared their place.
    VitalsRepository.prewarm();
    for (final tab in const [
      FeedTab.aroundYou,
      FeedTab.top,
      FeedTab.following,
      FeedTab.goodNews,
    ]) {
      if (isClosed ||
          tab == state.feedTab ||
          _leftTabs.containsKey(tab) ||
          !_warming.add(tab)) {
        continue;
      }
      try {
        final follows = StoryFollows.follows.value.keys;
        if (tab == FeedTab.following && follows.isEmpty) continue;
        final page = await _newsRepo.getFeed(
          limit: _pageSize,
          tab: tab,
          following: follows,
        );
        if (isClosed || tab == state.feedTab || _leftTabs.containsKey(tab)) {
          continue;
        }
        final clusterer = NewsClusterer()
          ..addAll(page.items.where((a) => a.impact != ArticleImpact.low));
        final cards = <ReelCard>[
          for (final s in clusterer.stories)
            NewsCard(s.primary, related: s.related),
        ];
        if (cards.isEmpty) continue;
        _leftTabs[tab] = _LeftTab(
          clusterer: clusterer,
          cursor: page.nextCursor,
          hasMore: page.hasMore,
          cards: cards,
          activeIndex: 0,
          pinned: null,
        );
        prefetchPhotos([
          for (final card in cards.take(2))
            if (card is NewsCard) ...[
              card.article.thumbnailUrl,
              card.article.imageUrl,
            ],
        ]);
      } catch (_) {
        // Opened later, it loads as it always did.
      } finally {
        _warming.remove(tab);
      }
    }
  }

  /// Keeps the tab on screen to come back to. Only a feed that loaded is
  /// worth coming back to; a failed or still loading one loads afresh next
  /// time.
  void _leaveTab() {
    if (state.cards.isNotEmpty && !state.loading) {
      _leftTabs[state.feedTab] = _LeftTab(
        clusterer: _clusterer,
        cursor: _cursor,
        hasMore: _hasMore,
        cards: state.cards,
        activeIndex: state.activeIndex,
        pinned: _pinned,
      );
    } else {
      _leftTabs.remove(state.feedTab);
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
        final page = await _page(before: _cursor);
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
      final known = state.cards.map((c) => c.id).toSet();
      emit(
        state.copyWith(
          cards: _cardsFromStories(),
          hasMore: _hasMore,
          loadingMore: false,
        ),
      );
      _requestCounts(state.cards.where((c) => !known.contains(c.id)));
    } catch (_) {
      if (generation == _generation) {
        emit(
          state.copyWith(
            loadingMore: false,
            interactionError: tr(
              'More stories couldn’t load. Tap Load more stories to retry.',
            ),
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
    _requestCounts(_aroundActive());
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
            interactionError: tr(
              'Theme changed for this session, but the preference could not be saved.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _onLikeToggled(ReelLikeToggled event, Emitter<ReelState> emit) {
    _countReaction('like', state.isLiked(event.article.id), event.article.id);
    return _toggleReaction(emit, event.article, like: true);
  }

  Future<void> _onDislikeToggled(
    ReelDislikeToggled event,
    Emitter<ReelState> emit,
  ) {
    _countReaction(
      'dislike',
      state.isDisliked(event.article.id),
      event.article.id,
    );
    return _toggleReaction(emit, event.article, like: false);
  }

  /// Signed out, a toggle does nothing (it asks the reader to sign in), so
  /// it is not counted.
  void _countReaction(String kind, bool wasOn, String id) {
    if (TokenStorage.token == null) return;
    Analytics.reaction(kind, id, on: !wasOn);
  }

  /// Counts a story as read when it becomes the one on screen: the first
  /// story of a load, a swipe to the next, or a tab switched to. An ad or a
  /// Pulse page between stories leaves the active story as it was.
  @override
  void onChange(Change<ReelState> change) {
    super.onChange(change);
    final next = change.nextState;
    final prev = change.currentState;
    if (prev.feedTab != next.feedTab) Analytics.feedTab(next.feedTab.name);
    if (next.cards.isEmpty) return;
    final sameStory =
        prev.cards.isNotEmpty &&
        prev.feedTab == next.feedTab &&
        prev.activeIndex == next.activeIndex &&
        identical(prev.activeCard, next.activeCard);
    if (sameStory) return;
    if (next.activeCard case NewsCard(:final article)) {
      Analytics.storyView(
        articleId: article.id,
        tab: next.feedTab.name,
        position: next.activeIndex,
        category: article.category,
        impact: article.impact.name,
      );
    }
  }

  /// Asks for the totals of whichever of [cards] are news stories. Its own
  /// event, so a slow counts call never holds up the next page of the feed.
  ///
  /// Totals asked for within [_countsFreshFor] are skipped unless [force]d,
  /// so swiping back and forth does not ask for the same totals over and over.
  void _requestCounts(Iterable<ReelCard> cards, {bool force = false}) {
    final now = _now();
    final ids = cards.whereType<NewsCard>().map((c) => c.id).where((id) {
      final askedAt = _countsAskedAt[id];
      return force ||
          askedAt == null ||
          now.difference(askedAt) >= _countsFreshFor;
    }).toList();
    if (ids.isEmpty) return;
    for (final id in ids) {
      _countsAskedAt[id] = now;
    }
    add(ReelCountsRequested(ids));
  }

  /// Totals are decoration: when they can't be had, the buttons simply show
  /// no numbers, and the next page or reload asks again.
  Future<void> _onCountsRequested(
    ReelCountsRequested event,
    Emitter<ReelState> emit,
  ) async {
    try {
      final fetched = await _interactionRepo.getCounts(event.articleIds);
      if (fetched.values.any((c) => c.dislikes != null)) {
        _dislikesPublished = true;
      }
      final next = Map<String, ReactionCounts>.from(state.counts);
      final now = _now();
      for (final id in event.articleIds) {
        // The reader's own reaction is already counted on screen, and a total
        // read this soon after it may not include it yet.
        final reactedAt = _reactedAt[id];
        if (reactedAt != null &&
            now.difference(reactedAt) < _ownReactionSettles) {
          continue;
        }
        // An id the API left out has no reactions; one already shown with a
        // number would otherwise keep a stale one.
        next[id] =
            fetched[id] ??
            ReactionCounts(dislikes: _dislikesPublished ? 0 : null);
      }
      emit(state.copyWith(counts: next));
    } catch (_) {}
  }

  /// Flips a like or dislike optimistically, then persists it.
  ///
  /// The two are exclusive, so turning one on turns the other off — the API
  /// does the same on its side — and the totals move with the icons. On
  /// failure both are put back as they were, relative to whatever the state
  /// holds by then, so a toggle landing meanwhile on another story survives.
  Future<void> _toggleReaction(
    Emitter<ReelState> emit,
    NewsArticle article, {
    required bool like,
  }) async {
    final account = TokenStorage.accountId;
    if (TokenStorage.token == null) return;
    final id = article.id;
    final wasLiked = state.isLiked(id);
    final wasDisliked = state.isDisliked(id);
    final on = like ? !wasLiked : !wasDisliked;
    _reactedAt[id] = _now();

    emit(
      _withReaction(
        id,
        liked: like ? on : wasLiked && !on,
        disliked: like ? wasDisliked && !on : on,
      ),
    );

    try {
      if (like) {
        await _interactionRepo.setLiked(article, on);
      } else {
        await _interactionRepo.setDisliked(article, on);
      }
    } catch (error) {
      if (error is ApiException && error.statusCode == 401) {
        emit(
          state.copyWith(
            liked: {},
            disliked: {},
            saved: {},
            interactionError:
                'Your session has expired. Sign in again to save or like articles.',
          ),
        );
        return;
      }
      if (account != TokenStorage.accountId) return;
      emit(
        _withReaction(id, liked: wasLiked, disliked: wasDisliked).copyWith(
          interactionError: like
              ? "Couldn't save your like. Check your connection."
              : "Couldn't save your dislike. Check your connection.",
        ),
      );
    }
  }

  /// The state with [id] liked/disliked as given, its totals moved by the
  /// difference from what the state holds now.
  ReelState _withReaction(
    String id, {
    required bool liked,
    required bool disliked,
  }) {
    final likeDelta = (liked ? 1 : 0) - (state.isLiked(id) ? 1 : 0);
    final dislikeDelta = (disliked ? 1 : 0) - (state.isDisliked(id) ? 1 : 0);
    final counts = Map<String, ReactionCounts>.from(state.counts);
    counts[id] =
        (counts[id] ?? ReactionCounts(dislikes: _dislikesPublished ? 0 : null))
            .adjust(likes: likeDelta, dislikes: dislikeDelta);
    return state.copyWith(
      liked: _withMembership(state.liked, id, liked),
      disliked: _withMembership(state.disliked, id, disliked),
      counts: counts,
    );
  }

  Future<void> _onSaveToggled(
    ReelSaveToggled event,
    Emitter<ReelState> emit,
  ) async {
    _countReaction('save', state.isSaved(event.article.id), event.article.id);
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
            disliked: {},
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

/// A tab the reader has left: what [ReelBloc] needs to show it again exactly
/// as it was and to carry on paging it.
class _LeftTab {
  final NewsClusterer clusterer;
  final String? cursor;
  final bool hasMore;
  final List<ReelCard> cards;
  final int activeIndex;
  final NewsArticle? pinned;

  const _LeftTab({
    required this.clusterer,
    required this.cursor,
    required this.hasMore,
    required this.cards,
    required this.activeIndex,
    required this.pinned,
  });
}

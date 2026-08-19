import 'package:flutter_bloc/flutter_bloc.dart';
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

  List<ReelCard> _cardsFromStories() => _clusterer.stories
      .map((s) => NewsCard(s.primary, related: s.related))
      .toList(growable: false);

  ReelBloc(this._newsRepo, this._interactionRepo)
      : super(ReelState.initial(const [])) {
    on<ReelPageChanged>(_onPageChanged);
    on<ReelThemeToggled>(_onThemeToggled);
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
    on<ReelInteractionErrorCleared>(_onInteractionErrorCleared);
    add(const ReelNewsRequested());
    add(const ReelInteractionsRequested());
  }

  /// Pulls the user's existing likes/bookmarks so the feed's icons are correct
  /// from the first frame. Failure is silent and non-blocking: an unauthenticated
  /// or offline user still gets the feed, just with everything drawn un-liked.
  Future<void> _onInteractionsRequested(
      ReelInteractionsRequested event, Emitter<ReelState> emit) async {
    try {
      final s = await _interactionRepo.getState();
      emit(state.copyWith(liked: s.liked, saved: s.saved));
    } catch (_) {
      // Leave the sets empty.
    }
  }

  void _onHomeReselected(ReelHomeReselected event, Emitter<ReelState> emit) {
    emit(state.copyWith(
      activeNavTab: 0,
      homeResetToken: state.homeResetToken + 1,
    ));
    add(const ReelNewsRequested());
  }

  void _onInteractionErrorCleared(
      ReelInteractionErrorCleared event, Emitter<ReelState> emit) {
    emit(state.copyWith(clearInteractionError: true));
  }

  Future<void> _onNewsRequested(
      ReelNewsRequested event, Emitter<ReelState> emit) async {
    emit(state.copyWith(loading: true, loadFailed: false));
    try {
      _clusterer = NewsClusterer();
      _cursor = null;
      _hasMore = true;
      final page = await _newsRepo.getFeed(limit: _pageSize);
      _cursor = page.nextCursor;
      _hasMore = page.hasMore;
      _clusterer.addAll(page.items);
      emit(state.copyWith(
        cards: _cardsFromStories(),
        activeIndex: 0,
        loading: false,
      ));
      // Eagerly pull a second page so there's a buffer of stories ready before
      // the user reaches the end of the first one.
      add(const ReelNewsLoadMore());
    } catch (_) {
      emit(state.copyWith(loading: false, loadFailed: true));
    }
  }

  Future<void> _onNewsLoadMore(
      ReelNewsLoadMore event, Emitter<ReelState> emit) async {
    if (_loadingMore || !_hasMore || _cursor == null) return;
    _loadingMore = true;
    try {
      // Keep fetching until at least one new story surfaces (a page can be all
      // duplicates of stories already in the feed) or we hit the retry cap.
      final before = _clusterer.storyCount;
      var fetches = 0;
      while (_hasMore && _cursor != null && fetches < _maxLoadMoreFetches) {
        fetches++;
        final page = await _newsRepo.getFeed(before: _cursor, limit: _pageSize);
        _cursor = page.nextCursor;
        _hasMore = page.hasMore;
        _clusterer.addAll(page.items);
        if (_clusterer.storyCount > before) break;
      }
      if (_clusterer.storyCount > before) {
        emit(state.copyWith(cards: _cardsFromStories()));
      }
    } catch (_) {
      // Leave the feed as-is; the next page change retries.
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

  void _onThemeToggled(ReelThemeToggled event, Emitter<ReelState> emit) {
    emit(state.copyWith(isDark: !state.isDark));
  }

  Future<void> _onLikeToggled(
      ReelLikeToggled event, Emitter<ReelState> emit) async {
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
      ReelSaveToggled event, Emitter<ReelState> emit) async {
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
    final wasOn = read().contains(article.id);

    emit(apply(_withMembership(read(), article.id, !wasOn)));

    try {
      await persist(article, !wasOn);
    } catch (_) {
      emit(apply(_withMembership(read(), article.id, wasOn))
          .copyWith(interactionError: failureMessage));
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

  void _onSentimentReacted(ReelSentimentReacted event, Emitter<ReelState> emit) {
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

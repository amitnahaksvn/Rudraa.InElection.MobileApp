import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../../news/data/repositories/news_interaction_repository.dart';
import '../../../news/domain/entities/feed_tab.dart';
import '../../domain/entities/reel_card.dart';

class ReelState extends Equatable {
  final List<ReelCard> cards;
  final int activeIndex;
  final bool isDark;
  final ThemeMode themeMode;
  final Set<String> liked;
  final Set<String> disliked;
  final Set<String> saved;

  /// Public like/dislike totals by article id, as last fetched and then moved
  /// by the reader's own taps. An article missing here has none yet.
  final Map<String, ReactionCounts> counts;
  final Map<String, String> pollVotes;
  final Set<String> revealed;
  final Map<String, int> sentimentReacts;
  final int activeNavTab;

  /// True while the first page of the feed is being fetched.
  final bool loading;

  /// True when the initial feed load failed and there's nothing to show.
  final bool loadFailed;
  final bool hasMore;
  final bool loadingMore;

  /// Bumped each time [cards] is replaced wholesale by a reload, as opposed to
  /// being appended to or having a single story removed.
  ///
  /// The feed page shows a brand-new pager for each token and cross-fades
  /// between them, which is what makes a Home tap land on the latest story
  /// without the reader first watching the pager scroll back through the feed
  /// they had just left. A counter rather than a bool because two reloads in a
  /// row must each be observable.
  final int feedToken;

  /// True while a reload is in flight over a feed that is already on screen.
  /// Distinct from [loading], which means there is nothing to show at all.
  final bool refreshing;

  /// Set when a like/dislike/save couldn't be persisted, so the feed can say so. The
  /// icon has already been reverted by the time this appears.
  final String? interactionError;

  /// The feed tab on screen.
  final FeedTab feedTab;

  const ReelState({
    required this.cards,
    required this.activeIndex,
    required this.isDark,
    this.themeMode = ThemeMode.system,
    required this.liked,
    this.disliked = const {},
    required this.saved,
    this.counts = const {},
    required this.pollVotes,
    required this.revealed,
    required this.sentimentReacts,
    required this.activeNavTab,
    this.loading = false,
    this.loadFailed = false,
    this.hasMore = true,
    this.loadingMore = false,
    this.feedToken = 0,
    this.refreshing = false,
    this.interactionError,
    this.feedTab = FeedTab.forYou,
  });

  factory ReelState.initial(List<ReelCard> cards) => ReelState(
    cards: cards,
    activeIndex: 0,
    // ReelBloc applies the saved mode (System for a new installation).
    isDark: true,
    liked: const {},
    saved: const {},
    pollVotes: const {},
    revealed: const {},
    sentimentReacts: const {},
    activeNavTab: 0,
    loading: true,
  );

  bool isLiked(String id) => liked.contains(id);
  bool isDisliked(String id) => disliked.contains(id);
  bool isSaved(String id) => saved.contains(id);
  String? voteFor(String id) => pollVotes[id];
  bool isRevealed(String id) => revealed.contains(id);
  int? reactFor(String id) => sentimentReacts[id];

  /// The card at [activeIndex]. Clamped so a transient index/cards mismatch
  /// during rapid feed growth can never throw a range error.
  ReelCard get activeCard => cards[activeIndex.clamp(0, cards.length - 1)];

  /// How many readers like [id], the reader included. Never less than the
  /// reader's own like, which may be newer than the fetched total.
  int likeCount(String id) {
    final n = counts[id]?.likes ?? 0;
    return isLiked(id) && n < 1 ? 1 : n;
  }

  /// How many readers dislike [id], or null while the API keeps that total to
  /// itself.
  int? dislikeCount(String id) {
    final n = counts[id]?.dislikes;
    if (n == null) return null;
    return isDisliked(id) && n < 1 ? 1 : n;
  }

  ReelState copyWith({
    List<ReelCard>? cards,
    int? activeIndex,
    bool? isDark,
    ThemeMode? themeMode,
    Set<String>? liked,
    Set<String>? disliked,
    Set<String>? saved,
    Map<String, ReactionCounts>? counts,
    Map<String, String>? pollVotes,
    Set<String>? revealed,
    Map<String, int>? sentimentReacts,
    int? activeNavTab,
    bool? loading,
    bool? loadFailed,
    bool? hasMore,
    bool? loadingMore,
    int? feedToken,
    bool? refreshing,
    String? interactionError,
    bool clearInteractionError = false,
    FeedTab? feedTab,
  }) {
    return ReelState(
      cards: cards ?? this.cards,
      activeIndex: activeIndex ?? this.activeIndex,
      isDark: isDark ?? this.isDark,
      themeMode:
          themeMode ??
          (isDark == null
              ? this.themeMode
              : (isDark ? ThemeMode.dark : ThemeMode.light)),
      liked: liked ?? this.liked,
      disliked: disliked ?? this.disliked,
      saved: saved ?? this.saved,
      counts: counts ?? this.counts,
      pollVotes: pollVotes ?? this.pollVotes,
      revealed: revealed ?? this.revealed,
      sentimentReacts: sentimentReacts ?? this.sentimentReacts,
      activeNavTab: activeNavTab ?? this.activeNavTab,
      loading: loading ?? this.loading,
      loadFailed: loadFailed ?? this.loadFailed,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      feedToken: feedToken ?? this.feedToken,
      refreshing: refreshing ?? this.refreshing,
      // A nullable field can't be cleared by passing null through copyWith —
      // null means "unchanged" — so clearing needs its own flag.
      interactionError: clearInteractionError
          ? null
          : (interactionError ?? this.interactionError),
      feedTab: feedTab ?? this.feedTab,
    );
  }

  @override
  List<Object?> get props => [
    cards,
    activeIndex,
    isDark,
    themeMode,
    liked,
    disliked,
    saved,
    counts,
    pollVotes,
    revealed,
    sentimentReacts,
    activeNavTab,
    loading,
    loadFailed,
    hasMore,
    loadingMore,
    feedToken,
    refreshing,
    interactionError,
    feedTab,
  ];
}

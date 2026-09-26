import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../domain/entities/reel_card.dart';

class ReelState extends Equatable {
  final List<ReelCard> cards;
  final int activeIndex;
  final bool isDark;
  final ThemeMode themeMode;
  final Set<String> liked;
  final Set<String> saved;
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

  /// Set when a like/save couldn't be persisted, so the feed can say so. The
  /// icon has already been reverted by the time this appears.
  final String? interactionError;

  const ReelState({
    required this.cards,
    required this.activeIndex,
    required this.isDark,
    this.themeMode = ThemeMode.system,
    required this.liked,
    required this.saved,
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
  bool isSaved(String id) => saved.contains(id);
  String? voteFor(String id) => pollVotes[id];
  bool isRevealed(String id) => revealed.contains(id);
  int? reactFor(String id) => sentimentReacts[id];

  /// The card at [activeIndex]. Clamped so a transient index/cards mismatch
  /// during rapid feed growth can never throw a range error.
  ReelCard get activeCard => cards[activeIndex.clamp(0, cards.length - 1)];

  int likeCount(String id) {
    for (final c in cards) {
      if (c.id == id) return c.likes + (isLiked(id) ? 1 : 0);
    }
    return isLiked(id) ? 1 : 0;
  }

  ReelState copyWith({
    List<ReelCard>? cards,
    int? activeIndex,
    bool? isDark,
    ThemeMode? themeMode,
    Set<String>? liked,
    Set<String>? saved,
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
      saved: saved ?? this.saved,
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
    );
  }

  @override
  List<Object?> get props => [
    cards,
    activeIndex,
    isDark,
    themeMode,
    liked,
    saved,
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
  ];
}

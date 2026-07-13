import 'package:equatable/equatable.dart';
import '../../domain/entities/reel_card.dart';

class ReelState extends Equatable {
  final List<ReelCard> cards;
  final int activeIndex;
  final bool isDark;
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

  const ReelState({
    required this.cards,
    required this.activeIndex,
    required this.isDark,
    required this.liked,
    required this.saved,
    required this.pollVotes,
    required this.revealed,
    required this.sentimentReacts,
    required this.activeNavTab,
    this.loading = false,
    this.loadFailed = false,
  });

  factory ReelState.initial(List<ReelCard> cards) => ReelState(
        cards: cards,
        activeIndex: 0,
        isDark: false,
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

  ReelCard get activeCard => cards[activeIndex];

  int likeCount(String id) {
    final card = cards.firstWhere((c) => c.id == id);
    return card.likes + (isLiked(id) ? 1 : 0);
  }

  ReelState copyWith({
    List<ReelCard>? cards,
    int? activeIndex,
    bool? isDark,
    Set<String>? liked,
    Set<String>? saved,
    Map<String, String>? pollVotes,
    Set<String>? revealed,
    Map<String, int>? sentimentReacts,
    int? activeNavTab,
    bool? loading,
    bool? loadFailed,
  }) {
    return ReelState(
      cards: cards ?? this.cards,
      activeIndex: activeIndex ?? this.activeIndex,
      isDark: isDark ?? this.isDark,
      liked: liked ?? this.liked,
      saved: saved ?? this.saved,
      pollVotes: pollVotes ?? this.pollVotes,
      revealed: revealed ?? this.revealed,
      sentimentReacts: sentimentReacts ?? this.sentimentReacts,
      activeNavTab: activeNavTab ?? this.activeNavTab,
      loading: loading ?? this.loading,
      loadFailed: loadFailed ?? this.loadFailed,
    );
  }

  @override
  List<Object?> get props => [
        cards,
        activeIndex,
        isDark,
        liked,
        saved,
        pollVotes,
        revealed,
        sentimentReacts,
        activeNavTab,
        loading,
        loadFailed,
      ];
}

import 'dart:math' as math;

/// Where ad pages sit among the feed's stories.
///
/// The feed's stories stay exactly as the bloc holds them; ads exist only in
/// the pager, as pages between stories. An ad goes after [everyN] stories,
/// less what [less] takes off each gap in turn, never as the last page, and
/// only once its ad
/// has actually loaded and the slot is still ahead of the reader: pages the
/// reader has already seen never move, and an unfilled slot is simply left out
/// rather than shown blank.
class FeedAdLayout<A> {
  int everyN;

  /// How many stories fewer than [everyN] each gap has, taken in turn.
  final List<int> less;

  /// Uneven gaps, so the next ad cannot be counted down to: at 7 that is 7
  /// stories, then 5, 6, 5, and again.
  static const varied = [0, 2, 1, 2];

  /// Story index an ad follows → that ad. Kept sorted by key on read.
  final Map<int, A> _placed = {};

  /// Slots passed by before an ad was ready: they stay without one.
  final Set<int> _skipped = {};

  FeedAdLayout(this.everyN, {this.less = const [0]}) : assert(everyN > 0);

  /// The stories an ad may follow, in order, among [cards] stories.
  Iterable<int> slots(int cards) sync* {
    var card = -1;
    for (var i = 0; ; i++) {
      card += math.max(1, everyN - less[i % less.length]);
      if (card >= cards - 1) return;
      yield card;
    }
  }

  /// Whether story [card] is one an ad follows.
  bool isSlot(int card) => slots(card + 2).contains(card);

  Iterable<MapEntry<int, A>> get placed => _placed.entries;

  /// Whether a page already follows story [card].
  bool has(int card) => _placed.containsKey(card);

  List<int> _positions(int cards) =>
      (_placed.keys.where((c) => c < cards - 1).toList()..sort());

  int pageCount(int cards) => cards + _positions(cards).length;

  /// What page [page] shows: a story index, or an ad.
  FeedSlot<A> slotAt(int page, int cards) {
    var adsBefore = 0;
    for (final c in _positions(cards)) {
      final adPage = c + 1 + adsBefore;
      if (page == adPage) return FeedSlot.ad(_placed[c] as A);
      if (page < adPage) break;
      adsBefore++;
    }
    return FeedSlot.story(page - adsBefore);
  }

  /// The page story [card] is on.
  int pageOfCard(int card, int cards) =>
      card + _positions(cards).where((c) => c < card).length;

  /// The next slot that may take an ad while the reader is on [currentPage]:
  /// after a whole group of stories, followed by at least one more story,
  /// and at least two pages ahead (the next page may already be built). Slots
  /// already passed are given up for good.
  int? nextOpenSlot(int cards, int currentPage) {
    for (final c in slots(cards)) {
      if (_placed.containsKey(c) || _skipped.contains(c)) continue;
      final adPage = pageOfCard(c, cards) + 1;
      if (adPage >= currentPage + 2) return c;
      _skipped.add(c);
    }
    return null;
  }

  void place(int afterCard, A ad) => _placed[afterCard] = ad;
}

/// One page of the pager: a story (by its index in the bloc's cards) or an ad.
class FeedSlot<A> {
  final int? card;
  final A? ad;
  const FeedSlot.story(int this.card) : ad = null;
  const FeedSlot.ad(A this.ad) : card = null;
  bool get isAd => ad != null;
}

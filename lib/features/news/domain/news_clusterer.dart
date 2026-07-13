import 'entities/news_article.dart';

/// A crawled story: the [primary] article shown in the feed, plus any near-
/// duplicate [related] articles that were folded into it (same headline, or the
/// same photo from the same source — typically the same story re-published or
/// covered again).
class ClusteredArticle {
  final NewsArticle primary;
  final List<NewsArticle> related;

  const ClusteredArticle(this.primary, this.related);
}

class _Cluster {
  final NewsArticle primary;
  final List<NewsArticle> related = [];
  _Cluster(this.primary);
}

/// De-duplicates a stream of crawled articles into distinct stories.
///
/// The feed returns many copies/variants of the same story (the same headline
/// crawled repeatedly, or a source running several pieces off one photo). This
/// collapses them so each story appears once, keeping the extras as "related".
///
/// It is stateful and cumulative: feed [addAll] each page as it arrives and the
/// clustering holds across pagination. Merge signals:
///   1. identical normalised title (an exact re-crawl), or
///   2. same source + same image URL **and** the headlines share at least
///      [_minSharedWords] significant words — so a story covered again folds in,
///      but two unrelated pieces reusing one stock photo do not.
class NewsClusterer {
  static const int _minSharedWords = 2;

  final List<_Cluster> _clusters = [];
  final Map<String, int> _byTitle = {};
  final Map<String, int> _byImage = {};

  /// Number of distinct stories seen so far.
  int get storyCount => _clusters.length;

  List<ClusteredArticle> get stories => _clusters
      .map((c) => ClusteredArticle(c.primary, List.unmodifiable(c.related)))
      .toList(growable: false);

  void addAll(Iterable<NewsArticle> articles) {
    for (final a in articles) {
      _add(a);
    }
  }

  void _add(NewsArticle a) {
    final titleKey = _titleKey(a.title);
    final imageKey = _imageKey(a);

    // 1. Exact title re-crawl — always the same story.
    final titleMatch = _byTitle[titleKey];
    if (titleKey.isNotEmpty && titleMatch != null) {
      _mergeInto(titleMatch, a, titleKey, imageKey);
      return;
    }

    // 2. Same source + photo, but only if the headlines actually overlap.
    if (imageKey != null) {
      final imageMatch = _byImage[imageKey];
      if (imageMatch != null &&
          _sharedWordCount(_clusters[imageMatch].primary.title, a.title) >=
              _minSharedWords) {
        _mergeInto(imageMatch, a, titleKey, imageKey);
        return;
      }
    }

    // 3. A new distinct story.
    final index = _clusters.length;
    _clusters.add(_Cluster(a));
    if (titleKey.isNotEmpty) _byTitle[titleKey] = index;
    // Don't clobber an existing image anchor — the first user of a photo keeps
    // it, so later same-photo articles are compared against that primary.
    if (imageKey != null) _byImage.putIfAbsent(imageKey, () => index);
  }

  void _mergeInto(int index, NewsArticle a, String titleKey, String? imageKey) {
    final cluster = _clusters[index];
    if (cluster.primary.id != a.id &&
        !cluster.related.any((r) => r.id == a.id)) {
      cluster.related.add(a);
    }
    if (titleKey.isNotEmpty) _byTitle[titleKey] = index;
    if (imageKey != null) _byImage[imageKey] = index;
  }

  /// Lowercased title with punctuation collapsed to single spaces. Keeps Latin,
  /// digits and the Devanagari range so Hindi headlines dedupe too.
  static String _titleKey(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9ऀ-ॿ]+'), ' ')
      .trim();

  /// Significant words (length ≥ 4) in a headline, ignoring order/duplicates.
  static Set<String> _significantWords(String title) => _titleKey(title)
      .split(' ')
      .where((w) => w.length >= 4)
      .toSet();

  static int _sharedWordCount(String a, String b) =>
      _significantWords(a).intersection(_significantWords(b)).length;

  /// `source|imageUrl`, or null when there's no image (nothing to key on).
  static String? _imageKey(NewsArticle a) {
    final img = a.imageUrl?.trim() ?? '';
    if (img.isEmpty) return null;
    return '${a.source}|$img';
  }
}

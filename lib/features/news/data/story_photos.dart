import '../domain/entities/news_article.dart';
import 'repositories/news_repository.dart';

/// The pictures on a story's "Story so far" card: a few from its other
/// developments.
///
/// Read once for each story and kept for the run of the app; a story that has
/// gained a development since is read again.
class StoryPhotos {
  static const int shown = 5;

  /// The card is for a story with this long a chronology; a shorter one keeps
  /// the one-line row.
  static const int developmentsNeeded = 5;

  static bool offered(NewsArticle article) =>
      article.hasTimeline && article.eventCount! >= developmentsNeeded;

  /// Reads a story's latest developments; a test can put its own here.
  static Future<List<NewsArticle>> Function(String incidentId) read =
      (incidentId) => NewsRepository().getLatestEvents(incidentId);

  static final Map<String, List<String>> _known = {};
  static final Set<String> _reading = {};

  static String _key(NewsArticle article) =>
      '${article.incidentId}/${article.eventCount}';

  /// [article]'s pictures: none until they are read, or if it has none.
  static List<String> of(NewsArticle article) =>
      _known[_key(article)] ?? const [];

  /// Reads the pictures unless they are in hand. True when there are new ones
  /// to draw.
  static Future<bool> load(NewsArticle article) async {
    final key = _key(article);
    if (!offered(article) || _known.containsKey(key) || !_reading.add(key)) {
      return false;
    }
    try {
      final photos = pick(article, await read(article.incidentId!));
      _known[key] = photos;
      return photos.isNotEmpty;
    } catch (_) {
      // Left unread: asked for again when the reader is next near the story.
      return false;
    } finally {
      _reading.remove(key);
    }
  }

  /// Up to [shown] different pictures from the other developments. The story's
  /// own, already on the screen above, makes up the number only when they are
  /// too few.
  static List<String> pick(
    NewsArticle article,
    List<NewsArticle> developments,
  ) {
    final seen = <String?>{article.imageUrl};
    final photos = <String>[];
    for (final other in developments) {
      if (other.id == article.id || !other.hasFetchableImage) continue;
      if (!seen.add(other.imageUrl)) continue;
      photos.add(other.cardImageUrl!);
      if (photos.length == shown) return photos;
    }
    if (article.hasFetchableImage) photos.add(article.cardImageUrl!);
    return photos;
  }
}

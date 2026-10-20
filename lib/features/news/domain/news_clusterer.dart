import 'entities/news_article.dart';

class ClusteredArticle {
  final NewsArticle primary;
  final List<NewsArticle> related;
  const ClusteredArticle(this.primary, this.related);
}

/// Preserve every eligible article as a vertical page. Incident association is
/// owned by the ingestion service; similar titles/photos must not hide events.
class NewsClusterer {
  final Map<String, NewsArticle> _articles = {};
  int get storyCount => _articles.length;
  List<ClusteredArticle> get stories => _articles.values
      .map((article) => ClusteredArticle(article, const []))
      .toList(growable: false);

  void addAll(Iterable<NewsArticle> articles) {
    for (final article in articles) {
      if (article.newsFeed && article.id.isNotEmpty) {
        _articles[article.id] = article;
      }
    }
  }
}

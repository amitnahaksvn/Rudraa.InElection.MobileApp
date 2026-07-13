import '../../../news/domain/entities/news_article.dart';
import 'leaning_data.dart';
import 'reel_card.dart';

/// A [ReelCard] that carries a live crawled [NewsArticle], so real news can flow
/// through the same full-screen, swipeable main feed as the editorial cards.
///
/// News items have no media-leaning analysis or fact-check verdict, so those
/// base fields are left neutral — the news card widget doesn't render them.
class NewsCard extends ReelCard {
  final NewsArticle article;

  /// Near-duplicate articles folded into this story (same headline, or same
  /// photo from the same source). Surfaced as "Related" on the detail page.
  final List<NewsArticle> related;

  NewsCard(this.article, {this.related = const []})
      : super(
          id: article.id,
          topic: article.category,
          factCheck: FactCheck.none,
          readers: 0,
          likes: 0,
          comments: 0,
          shares: 0,
          leaning: const LeaningData(left: 0, center: 0, right: 0, sources: 0),
          outlets: const [],
        );

  @override
  CardType get type => CardType.news;

  @override
  List<Object?> get props => [id];
}

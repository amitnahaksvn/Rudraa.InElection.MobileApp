import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';

NewsArticle _article({String? imageUrl, String? thumbnailUrl}) => NewsArticle(
  id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
  title: 'A development',
  summary: '',
  source: 'Source',
  url: 'https://example.com',
  category: 'News',
  imageUrl: imageUrl,
  thumbnailUrl: thumbnailUrl,
);

void main() {
  group('NewsArticle.cardImageUrl', () {
    test('prefers the thumbnail when there is one', () {
      final article = _article(
        imageUrl: 'https://example.com/full.jpg',
        thumbnailUrl: 'https://example.com/full-thumb.jpg',
      );
      expect(article.cardImageUrl, 'https://example.com/full-thumb.jpg');
    });

    test('falls back to the full picture when there is no thumbnail', () {
      final article = _article(imageUrl: 'https://example.com/full.jpg');
      expect(article.cardImageUrl, 'https://example.com/full.jpg');
    });

    test('is null when the article has neither', () {
      final article = _article();
      expect(article.cardImageUrl, isNull);
    });
  });

  test('NewsArticle.fromJson reads thumbnailUrl', () {
    final article = NewsArticle.fromJson({
      'id': 'a',
      'title': 't',
      'summary': 's',
      'source': 'src',
      'url': 'https://example.com',
      'category': 'News',
      'imageUrl': 'https://example.com/full.jpg',
      'thumbnailUrl': 'https://example.com/full-thumb.jpg',
    });

    expect(article.thumbnailUrl, 'https://example.com/full-thumb.jpg');
    expect(article.cardImageUrl, 'https://example.com/full-thumb.jpg');
  });

  test('NewsArticle.fromJson with no thumbnailUrl field leaves it null', () {
    final article = NewsArticle.fromJson({
      'id': 'a',
      'title': 't',
      'summary': 's',
      'source': 'src',
      'url': 'https://example.com',
      'category': 'News',
      'imageUrl': 'https://example.com/full.jpg',
    });

    expect(article.thumbnailUrl, isNull);
    expect(article.cardImageUrl, 'https://example.com/full.jpg');
  });
}

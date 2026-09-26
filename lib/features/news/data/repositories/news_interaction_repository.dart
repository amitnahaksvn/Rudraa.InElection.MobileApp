import '../../../../core/network/api_client.dart';
import '../../domain/entities/news_article.dart';

/// The article ids the signed-in user has liked and saved.
class InteractionState {
  final Set<String> liked;
  final Set<String> saved;

  const InteractionState({this.liked = const {}, this.saved = const {}});

  factory InteractionState.fromJson(Map<String, dynamic> json) =>
      InteractionState(
        liked: _ids(json['likedArticleIds']),
        saved: _ids(json['savedArticleIds']),
      );

  static Set<String> _ids(dynamic v) =>
      (v as List<dynamic>?)?.map((e) => e.toString()).toSet() ?? const {};
}

/// Likes and bookmarks on news articles, stored on the election WebAPI against
/// the signed-in user (`/api/NewsInteractions`).
///
/// The articles themselves come from a different service ([kNewsBaseUrl]) and
/// that feed is a rolling window, so the API stores a *snapshot* of each article
/// rather than a reference — every write sends the fields to keep. That's why
/// [setLiked] and [setSaved] take a whole [NewsArticle] instead of just an id.
class NewsInteractionRepository {
  final ApiClient _client;

  NewsInteractionRepository(this._client);

  static const _base = '/api/NewsInteractions';

  Future<InteractionState> getState() async {
    final data = await _client.get('$_base/state') as Map<String, dynamic>;
    return InteractionState.fromJson(data);
  }

  Future<void> setLiked(NewsArticle article, bool liked) =>
      _write('liked', article, liked);

  Future<void> setSaved(NewsArticle article, bool saved) =>
      _write('saved', article, saved);

  Future<void> _write(String list, NewsArticle article, bool on) async {
    if (on) {
      final saved = await _client.post('$_base/$list', _snapshot(article));
      if (saved == false) {
        throw const ApiException(422, 'The article was not saved.');
      }
    } else {
      await _client.delete('$_base/$list/${Uri.encodeComponent(article.id)}');
    }
  }

  /// Reads back a saved/liked list as [NewsArticle]s so the same feed card
  /// widget renders them. The API returns the snapshot it stored, whose field
  /// names line up with the feed payload apart from the id.
  Future<List<NewsArticle>> getSaved() => _list('saved');

  Future<List<NewsArticle>> getLiked() => _list('liked');

  Future<List<NewsArticle>> _list(String list) async {
    final data = await _client.get('$_base/$list') as List<dynamic>;
    return data
        .map((e) => _fromSnapshot(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Map<String, dynamic> _snapshot(NewsArticle a) => {
    'articleId': a.id,
    'title': a.title,
    'summary': a.summary,
    'source': a.source,
    'url': a.url,
    'imageUrl': a.imageUrl,
    'category': a.category,
    // The date the reader saw, which is the event's — the snapshot has one
    // date column, and a saved story showing a different day from the feed
    // it was saved off reads as a bug.
    'publishedAt': a.displayTime?.toUtc().toIso8601String(),
  };

  NewsArticle _fromSnapshot(Map<String, dynamic> json) => NewsArticle(
    id: json['articleId'] as String? ?? '',
    title: json['title'] as String? ?? '',
    summary: json['summary'] as String? ?? '',
    source: json['source'] as String? ?? '',
    url: json['url'] as String? ?? '',
    imageUrl: json['imageUrl'] as String?,
    category: json['category'] as String? ?? 'General',
    eventDate: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
    crawledAt: DateTime.tryParse(json['interactedAt'] as String? ?? ''),
  );
}

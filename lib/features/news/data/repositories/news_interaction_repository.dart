import '../../../../core/network/api_client.dart';
import '../../domain/entities/news_article.dart';

/// The article ids the signed-in user has liked, disliked and saved.
class InteractionState {
  final Set<String> liked;
  final Set<String> disliked;
  final Set<String> saved;

  const InteractionState({
    this.liked = const {},
    this.disliked = const {},
    this.saved = const {},
  });

  factory InteractionState.fromJson(Map<String, dynamic> json) =>
      InteractionState(
        liked: _ids(json['likedArticleIds']),
        disliked: _ids(json['dislikedArticleIds']),
        saved: _ids(json['savedArticleIds']),
      );

  static Set<String> _ids(dynamic v) =>
      (v as List<dynamic>?)?.map((e) => e.toString()).toSet() ?? const {};
}

/// How many readers have liked and disliked one article.
///
/// [dislikes] is null while the API isn't publishing dislike totals — the
/// reader's own dislike is still recorded and shown, just not the tally.
class ReactionCounts {
  final int likes;
  final int? dislikes;

  const ReactionCounts({this.likes = 0, this.dislikes});

  factory ReactionCounts.fromJson(Map<String, dynamic> json) => ReactionCounts(
    likes: (json['likes'] as num?)?.toInt() ?? 0,
    dislikes: (json['dislikes'] as num?)?.toInt(),
  );

  /// These counts moved by the reader's own change of heart. Never below zero:
  /// the totals may predate the reaction being taken back.
  ReactionCounts adjust({int likes = 0, int dislikes = 0}) => ReactionCounts(
    likes: (this.likes + likes).clamp(0, 1 << 31),
    dislikes: this.dislikes == null
        ? null
        : (this.dislikes! + dislikes).clamp(0, 1 << 31),
  );

  @override
  bool operator ==(Object other) =>
      other is ReactionCounts &&
      other.likes == likes &&
      other.dislikes == dislikes;

  @override
  int get hashCode => Object.hash(likes, dislikes);
}

/// Likes, dislikes and bookmarks on news articles, stored on the election WebAPI against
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

  /// Unlike the other two, a dislike stores no snapshot — nothing lists them
  /// back — so only the id goes up. The API clears a like on the same article.
  Future<void> setDisliked(NewsArticle article, bool disliked) async {
    final path = '$_base/disliked/${Uri.encodeComponent(article.id)}';
    if (disliked) {
      final ok = await _client.post(path, const {});
      if (ok == false) {
        throw const ApiException(422, 'The dislike was not saved.');
      }
    } else {
      await _client.delete(path);
    }
  }

  /// Public like (and, when published, dislike) totals for [ids], keyed by
  /// article id. Articles nobody has reacted to are absent. Open to guests.
  static const maxCountIds = 50;

  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async {
    final list = ids.where((id) => id.isNotEmpty).toSet().toList();
    final counts = <String, ReactionCounts>{};
    for (var i = 0; i < list.length; i += maxCountIds) {
      final batch = list.skip(i).take(maxCountIds).map(Uri.encodeComponent);
      final data =
          await _client.get('$_base/counts?ids=${batch.join(',')}')
              as Map<String, dynamic>;
      data.forEach((id, value) {
        counts[id] = ReactionCounts.fromJson(value as Map<String, dynamic>);
      });
    }
    return counts;
  }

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

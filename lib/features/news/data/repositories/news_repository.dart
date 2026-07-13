import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/news_article.dart';

/// Talks to the standalone news-feed service ([kNewsBaseUrl]). The feed is
/// cursor-paginated: the first call omits `before`, and each subsequent call
/// passes the previous page's [NewsFeedPage.nextCursor] to walk backwards in
/// time. A generous timeout absorbs the host's free-tier cold starts.
class NewsRepository {
  final ApiClient _client;

  NewsRepository()
      : _client = const ApiClient(
          baseUrl: kNewsBaseUrl,
          timeout: Duration(seconds: 60),
        );

  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    String? sourceType,
    String? source,
    String? category,
  }) async {
    final params = <String>[
      'limit=$limit',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
      if (sourceType != null)
        'sourceType=${Uri.encodeQueryComponent(sourceType)}',
      if (source != null) 'source=${Uri.encodeQueryComponent(source)}',
      if (category != null) 'category=${Uri.encodeQueryComponent(category)}',
    ];
    final data =
        await _client.get('/api/news-feed?${params.join('&')}')
            as Map<String, dynamic>;
    return NewsFeedPage.fromJson(data);
  }

  Future<NewsFilterOptions> getFilterOptions() async {
    final data = await _client.get('/api/news-feed/filter-options')
        as Map<String, dynamic>;
    return NewsFilterOptions.fromJson(data);
  }
}

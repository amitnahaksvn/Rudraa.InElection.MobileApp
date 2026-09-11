import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/news_article.dart';

/// Reads the curated Cosmos projection through the election API. The feed is
/// cursor-paginated: the first call omits `before`, and each subsequent call
/// passes the previous page's [NewsFeedPage.nextCursor] to walk backwards in
/// ingestion order, using a stable ID cursor.
class NewsRepository {
  final ApiClient _client;

  NewsRepository({ApiClient? client})
    : _client =
          client ??
          const ApiClient(baseUrl: kBaseUrl, timeout: Duration(seconds: 30));

  Future<NewsFeedPage> getFeed({String? before, int limit = 25}) async {
    final params = <String>[
      'limit=$limit',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
    ];
    final data =
        await _client.get('/api/NewsFeed?${params.join('&')}')
            as Map<String, dynamic>;
    final page = NewsFeedPage.fromJson(data);
    return NewsFeedPage(
      items: page.items.where((article) => article.newsFeed).toList(),
      nextCursor: page.nextCursor,
    );
  }

  Future<StoryTimeline> getTimeline(String incidentId, {String? after}) async {
    final query = after == null
        ? ''
        : '?after=${Uri.encodeQueryComponent(after)}';
    final data =
        await _client.get(
              '/api/NewsFeed/incidents/${Uri.encodeComponent(incidentId)}$query',
            )
            as Map<String, dynamic>;
    return StoryTimeline.fromJson(data);
  }

  /// The publisher directory continues to come from the ingestion service.
  Future<NewsFilterOptions> getFilterOptions() async {
    const directoryClient = ApiClient(
      baseUrl: kNewsBaseUrl,
      timeout: Duration(seconds: 30),
    );
    final data =
        await directoryClient.get('/api/news-feed/filter-options')
            as Map<String, dynamic>;
    return NewsFilterOptions.fromJson(data);
  }
}

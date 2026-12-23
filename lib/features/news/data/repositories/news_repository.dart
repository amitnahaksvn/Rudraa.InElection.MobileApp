import '../../../../core/constants/api_constants.dart';
import '../../../../core/localization/news_language.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/feed_tab.dart';
import '../../domain/entities/news_article.dart';
import '../around_you.dart';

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

  /// One page of [tab]. [following] is the followed stories' incident ids,
  /// for [FeedTab.following]: with none there is nothing to ask for.
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async {
    final ids = following.take(100).toList();
    if (tab == FeedTab.following && ids.isEmpty) {
      return const NewsFeedPage(items: [], nextCursor: null);
    }
    // Around You asks for one state's stories; with no state there are none.
    final state = tab == FeedTab.aroundYou ? await AroundYou.current() : null;
    if (tab == FeedTab.aroundYou && state == null) {
      return const NewsFeedPage(items: [], nextCursor: null);
    }
    final params = <String>[
      'limit=$limit',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
      if (tab.apiValue != null) 'tab=${tab.apiValue}',
      if (tab == FeedTab.following) 'incidents=${ids.join(',')}',
      if (state != null) 'state=${Uri.encodeQueryComponent(state)}',
    ];
    final data =
        await _client.getPublic(
              withNewsLanguage('/api/NewsFeed?${params.join('&')}'),
            )
            as Map<String, dynamic>;
    final page = NewsFeedPage.fromJson(data);
    return NewsFeedPage(
      // First-release main feed: retain eligible photographed stories, excluding
      // low-priority developments. Timeline and individual-article reads stay
      // unfiltered, so those developments remain available in Story So Far.
      items: page.items
          .where(
            (article) =>
                article.newsFeed &&
                hasHeadline(article.title) &&
                article.hasFetchableImage &&
                article.impact != ArticleImpact.low,
          )
          .toList(),
      nextCursor: page.nextCursor,
    );
  }

  /// Stories matching [query] across the whole archive, best and most recent
  /// first (matched server-side in Postgres, never by scanning the feed store).
  /// [before] is the previous page's [NewsFeedPage.nextCursor].
  Future<NewsFeedPage> search(
    String query, {
    String? before,
    int limit = 20,
  }) async {
    final params = <String>[
      'q=${Uri.encodeQueryComponent(query)}',
      'limit=$limit',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
    ];
    final data =
        await _client.getPublic(
              withNewsLanguage('/api/NewsFeed/search?${params.join('&')}'),
            )
            as Map<String, dynamic>;
    final page = NewsFeedPage.fromJson(data);
    return NewsFeedPage(
      items: page.items.where((a) => hasHeadline(a.title)).toList(),
      nextCursor: page.nextCursor,
    );
  }

  /// One article by id, for a shared link opened in the app.
  Future<NewsArticle> getArticle(String articleId) async {
    final data =
        await _client.getPublic(
              withNewsLanguage(
                '/api/NewsFeed/articles/${Uri.encodeComponent(articleId)}',
              ),
            )
            as Map<String, dynamic>;
    return NewsArticle.fromJson(data);
  }

  /// The incident's events, newest first. [before] walks back through older
  /// developments, mirroring the feed's cursor.
  Future<StoryTimeline> getTimeline(String incidentId, {String? before}) async {
    final query = before == null
        ? ''
        : '?before=${Uri.encodeQueryComponent(before)}';
    final data =
        await _client.getPublic(
              withNewsLanguage(
                '/api/NewsFeed/incidents/${Uri.encodeComponent(incidentId)}$query',
              ),
            )
            as Map<String, dynamic>;
    final timeline = StoryTimeline.fromJson(data);
    return StoryTimeline(
      description: timeline.description,
      items: timeline.items.where((a) => hasHeadline(a.title)).toList(),
      nextCursor: timeline.nextCursor,
    );
  }

  /// The incident's newest few events, for the pictures on a story's card: a
  /// small read, where [getTimeline] takes a whole page. Pictures only, so it
  /// asks for no language.
  Future<List<NewsArticle>> getLatestEvents(String incidentId) async {
    final data =
        await _client.getPublic(
              '/api/NewsFeed/incidents/${Uri.encodeComponent(incidentId)}?limit=12',
            )
            as Map<String, dynamic>;
    return StoryTimeline.fromJson(data).items;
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

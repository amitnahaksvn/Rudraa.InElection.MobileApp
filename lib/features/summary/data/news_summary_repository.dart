import '../../../core/localization/news_language.dart';
import '../../../core/network/api_client.dart';
import '../domain/news_summary.dart';

/// Reads week and day summaries from the election API, newest first.
class NewsSummaryRepository {
  final ApiClient _client;

  NewsSummaryRepository({ApiClient? client})
    : _client = client ?? const ApiClient(timeout: Duration(seconds: 30));

  /// A page of periods. [before] is the previous page's
  /// [SummaryPage.nextBefore], to walk back to older ones.
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async {
    final params = [
      'limit=${limit ?? (kind == SummaryKind.week ? 4 : 7)}',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
    ];
    final data =
        await _client.getPublic(
              withNewsLanguage(
                '/api/NewsSummaries/${kind.path}?${params.join('&')}',
              ),
              cacheFor: const Duration(minutes: 10),
            )
            as Map<String, dynamic>;
    return SummaryPage.fromJson(data);
  }
}

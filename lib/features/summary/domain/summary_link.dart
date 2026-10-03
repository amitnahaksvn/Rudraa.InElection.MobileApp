import 'news_summary.dart';

/// The app link that opens the summaries: `civix://summary/day` or
/// `civix://summary/week`, as carried by the evening summary alerts.
///
/// No date: the summary page always opens on the newest period, which is the
/// one the alert announced.
class SummaryLink {
  /// The summary [uri] opens, or null when it isn't one of ours. As strict as
  /// [ArticleLink]: an incoming link is attacker-controlled.
  static SummaryKind? kindOf(Uri uri) {
    if (uri.scheme != 'civix' || uri.host != 'summary') return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 1 || uri.hasQuery || uri.hasFragment) return null;
    return switch (segments.single) {
      'day' => SummaryKind.day,
      'week' => SummaryKind.week,
      _ => null,
    };
  }
}

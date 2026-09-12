import '../../../core/constants/api_constants.dart';

/// The shareable address of a single article.
///
/// A share has to work for two recipients at once: someone with the app should
/// land on the story inside it, and someone without should still be able to
/// read it. So the shared link is an ordinary https URL — `{host}/a/{id}` — that
/// iOS and Android claim for the app as a Universal Link / App Link, and that
/// otherwise opens a page offering the app and the publisher's own story.
///
/// `inelection://article/{id}` is the same destination by custom scheme. It is
/// what the landing page uses to hand the story to an install the platform
/// association hasn't reached, so the app has to answer to both forms.
class ArticleLink {
  static const String scheme = 'inelection';

  /// The path segment the landing route and the association files agree on.
  /// Short because the URL gets pasted into chat apps and read by people.
  static const String pathPrefix = 'a';

  /// The link to share for [articleId].
  static Uri share(String articleId) =>
      Uri.parse('$kShareBaseUrl/$pathPrefix/${Uri.encodeComponent(articleId)}');

  /// The article [uri] names, or null when it isn't one of ours.
  ///
  /// Accepts both forms the app can be launched with, and is deliberately
  /// strict about the shape: an incoming link is attacker-controlled, and a
  /// loose match here would turn any tapped URL into a lookup we then perform.
  static String? articleIdOf(Uri uri) {
    final segments = uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (uri.scheme == scheme) {
      // inelection://article/<id> — the host carries "article" rather than a
      // path segment, because the authority comes first in a custom-scheme URI.
      final parts = [
        if (uri.host.isNotEmpty) uri.host,
        ...segments,
      ];
      if (parts.length != 2 || parts.first != 'article') return null;
      return _articleId(parts.last);
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    if (segments.length != 2 || segments.first != pathPrefix) return null;
    return _articleId(segments.last);
  }

  /// Feed IDs are Mongo ObjectIds: 24 hex characters, nothing else.
  static String? _articleId(String value) =>
      RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(value) ? value : null;
}

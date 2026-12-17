import 'watch_next_repository.dart';

/// Where a title is on the service it streams on.
///
/// TMDB names the service but not the title's page there, so the link is the
/// service's own search for the title, at the address its website uses. The
/// services' apps claim their websites' addresses (universal links on iOS,
/// app links on Android), so the link opens the app on a phone that has it
/// and the website on one that does not.
abstract final class WatchLinks {
  /// Each service's search, by the name TMDB gives the service. A service
  /// is here only once its search address is known; for the rest there is
  /// no link.
  static final Map<String, Uri Function(String title)> _searches = {
    'netflix': (t) => Uri.https('www.netflix.com', '/search', {'q': t}),
    'prime video': (t) => Uri.https(
      'www.primevideo.com',
      '/search/ref=atv_nb_sug',
      {'ie': 'UTF8', 'phrase': t},
    ),
    'jiohotstar': (t) =>
        Uri.https('www.hotstar.com', '/in/explore', {'search_query': t}),
    'zee5': (t) => Uri.https('www.zee5.com', '/search', {'q': t}),
    // SonyLIV's site has named the words both ways, so it gets both.
    'sonyliv': (t) =>
        Uri.https('www.sonyliv.com', '/search', {'searchTerm': t, 'q': t}),
    'aha': (t) => Uri.https('www.aha.video', '/search', {'q': t}),
    'apple tv': (t) => Uri.https('tv.apple.com', '/in/search', {'term': t}),
    'amazon mx player': (t) =>
        Uri.https('www.mxplayer.in', '/search', {'q': t}),
    'manoramamax': (t) => Uri.https('www.manoramamax.com', '/search', {'q': t}),
  };

  /// Where to watch [film], or null for a film in cinemas or on a service
  /// with no link.
  static Uri? of(WatchFilm film) {
    final service = film.provider?.trim().toLowerCase();
    return service == null ? null : _searches[service]?.call(film.title);
  }
}

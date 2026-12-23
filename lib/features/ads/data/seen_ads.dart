import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps a reader from meeting the same full-page AdMob ad over and over. AdMob
/// chooses what comes back for a request; the app can only turn down an ad the
/// reader has seen enough. The small ad under a story is not limited: turning
/// one down would leave its space empty.
class SeenAds {
  /// The most times one ad is seen within [window].
  static const maxShows = 2;
  static const window = Duration(hours: 1);

  /// Answered by AppDelegate / MainActivity: what the ad loaded under a key
  /// says, AdMob giving no id of its own to tell ads apart by.
  static const channel = MethodChannel('civix/ads');

  /// The clock; replaced in tests.
  static DateTime Function() now = DateTime.now;

  static final Map<String, List<DateTime>> _shows = {};

  /// Ads loaded and not yet seen, by key. They count against [maxShows], so
  /// no more of one ad are queued up than may be shown.
  static final Map<String, ({String ad, DateTime since})> _held = {};
  static int _keys = 0;

  /// A tag for one ad request, passed to the native view's factory.
  static String newKey() => 'ad${_keys++}';

  /// Whether the ad loaded under [key] may be shown, holding it if so. One
  /// that cannot be told apart is let through.
  static Future<bool> allow(String key) async {
    String? ad;
    try {
      ad = await channel.invokeMethod<String>('identity', key);
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
    if (ad == null || ad.isEmpty) return true;
    final time = now();
    bool old(DateTime then) => time.difference(then) >= window;
    _held.removeWhere((_, held) => old(held.since));
    final seen = (_shows[ad]?..removeWhere(old))?.length ?? 0;
    final waiting = _held.values.where((held) => held.ad == ad).length;
    if (seen + waiting >= maxShows) {
      debugPrint('AdMob: turned down a repeat ($ad)');
      return false;
    }
    _held[key] = (ad: ad, since: time);
    return true;
  }

  /// The ad under [key] is on screen.
  static void shown(String key) {
    final held = _held.remove(key);
    if (held != null) _shows.putIfAbsent(held.ad, () => []).add(now());
  }

  /// The ad under [key] is done with: if never seen, it no longer counts.
  static void release(String key) => _held.remove(key);

  @visibleForTesting
  static void reset() {
    _shows.clear();
    _held.clear();
    now = DateTime.now;
  }
}

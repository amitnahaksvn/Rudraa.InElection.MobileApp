import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps a reader from meeting the same AdMob ad over and over. AdMob chooses
/// what comes back for a request; the app can only turn down an ad it has
/// shown enough.
class SeenAds {
  /// The most times one ad is shown within [window].
  static const maxShows = 2;
  static const window = Duration(hours: 1);

  /// Answered by AppDelegate / MainActivity: what the ad loaded under a key
  /// says, AdMob giving no id of its own to tell ads apart by.
  static const channel = MethodChannel('civix/ads');

  /// The clock; replaced in tests.
  static DateTime Function() now = DateTime.now;

  static final Map<String, List<DateTime>> _shows = {};
  static int _keys = 0;

  /// A tag for one ad request, passed to the native view's factory.
  static String newKey() => 'ad${_keys++}';

  /// Whether the ad loaded under [key] may be shown, counting it if so. One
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
    final shows = _shows.putIfAbsent(ad, () => [])
      ..removeWhere((shown) => time.difference(shown) >= window);
    if (shows.length >= maxShows) {
      debugPrint('AdMob: turned down a repeat ($ad)');
      return false;
    }
    shows.add(time);
    return true;
  }

  @visibleForTesting
  static void reset() {
    _shows.clear();
    now = DateTime.now;
  }
}

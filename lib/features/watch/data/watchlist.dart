import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import 'watch_next_repository.dart';

/// The categories a title is kept in on the watchlist.
enum WatchCategory {
  want('want', 'Want to watch'),
  watching('watching', 'Watching'),
  watched('watched', 'Watched');

  /// The API's name for it.
  final String apiValue;
  final String label;

  const WatchCategory(this.apiValue, this.label);

  static WatchCategory? parse(Object? value) {
    for (final category in values) {
      if (category.apiValue == value) return category;
    }
    return null;
  }
}

/// A title on the watchlist: the title as the app had it when it was kept,
/// its category, and when it was added or last moved.
class WatchlistEntry {
  final WatchFilm film;
  final WatchCategory category;
  final DateTime updatedAt;

  const WatchlistEntry({
    required this.film,
    required this.category,
    required this.updatedAt,
  });

  /// An entry as the API lists it, and as this device keeps it: the title's
  /// kind and TMDB id, its category, its name and poster, and its details (a
  /// film as [WatchFilm.parse] reads one). Null for what is not an entry.
  static WatchlistEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final category = WatchCategory.parse(json['category']);
    final id = json['id'], title = json['title'], kind = json['kind'];
    if (category == null ||
        id is! num ||
        title is! String ||
        (kind != 'movie' && kind != 'tv')) {
      return null;
    }
    final details = json['details'];
    final poster = json['poster'];
    final film =
        WatchFilm.parse(
          details is Map ? {...details, 'id': id, 'kind': kind} : null,
        ) ??
        WatchFilm(
          id: id.toInt(),
          title: title,
          date: '',
          kind: kind as String,
          poster: poster is String ? poster : null,
        );
    return WatchlistEntry(
      film: film,
      category: category,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toJson() => {
    'kind': film.kind,
    'id': film.id,
    'category': category.apiValue,
    'title': film.title,
    'poster': film.poster,
    'details': film.toJson(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

/// The films and series the reader keeps from the Watch Next tab, each in a
/// category: to watch, watching or watched.
///
/// Kept on this device, so a guest has a watchlist too, and for a signed-in
/// reader in the account as well (`/api/Watchlist`, in the API's Postgres), so
/// it is the same on every device. A change is sent at once; one the API
/// missed is sent again by [sync], which then brings the account's list to
/// this device. A guest's list joins the account at sign-in; signing out takes
/// the account's list off the device, and signing in brings it back.
class Watchlist {
  static const _entriesKey = 'watchlist';
  static const _pendingKey = 'watchlist_pending';
  static const _base = '/api/Watchlist';

  /// The titles kept, by [keyOf].
  static final ValueNotifier<Map<String, WatchlistEntry>> entries =
      ValueNotifier(const {});

  /// The titles whose latest change (kept, moved or taken off) the API has
  /// not taken yet, by [keyOf]; sent again by [sync].
  static Set<String> _pending = {};

  /// The client the API is called with; tests replace it.
  @visibleForTesting
  static ApiClient client = const ApiClient(timeout: Duration(seconds: 20));

  /// Whether a reader was signed in when the session last changed, so a
  /// sign-in and a sign-out can be told apart.
  static bool _signedIn = false;

  /// A title's key, and its address under the API's: its kind and TMDB id
  /// (TMDB numbers films and series apart).
  static String keyOf(WatchFilm film) => '${film.kind}/${film.id}';

  /// The entries among [items] (as the API lists them), by [keyOf].
  static Map<String, WatchlistEntry> _byKey(Iterable<Object?> items) => {
    for (final entry in [
      for (final item in items) ?WatchlistEntry.fromJson(item),
    ])
      keyOf(entry.film): entry,
  };

  static WatchCategory? categoryOf(WatchFilm film) =>
      entries.value[keyOf(film)]?.category;

  /// The titles kept in [category], the latest added or moved first.
  static List<WatchlistEntry> inCategory(WatchCategory category) =>
      entries.value.values.where((e) => e.category == category).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  static Future<void> init() async {
    _signedIn = TokenStorage.isAuthenticated;
    TokenStorage.changes
      ..removeListener(_sessionChanged)
      ..addListener(_sessionChanged);
    final prefs = await SharedPreferences.getInstance();
    List<dynamic> list;
    try {
      list = jsonDecode(prefs.getString(_entriesKey) ?? '[]') as List<dynamic>;
    } catch (_) {
      list = const [];
    }
    entries.value = _byKey(list);
    _pending = (prefs.getStringList(_pendingKey) ?? const []).toSet();
  }

  /// Keeps [film] in [category], or moves it there: here at once, then in
  /// the account when signed in.
  static Future<void> put(WatchFilm film, WatchCategory category) {
    final key = keyOf(film);
    return _change(key, {
      ...entries.value,
      key: WatchlistEntry(
        film: film,
        category: category,
        updatedAt: DateTime.now(),
      ),
    });
  }

  /// Takes [film] off the watchlist: here at once, then in the account when
  /// signed in.
  static Future<void> remove(WatchFilm film) {
    final key = keyOf(film);
    return _change(key, {...entries.value}..remove(key));
  }

  static Future<void> _change(
    String key,
    Map<String, WatchlistEntry> next,
  ) async {
    entries.value = next;
    _pending.add(key);
    await _store();
    if (TokenStorage.isAuthenticated) await _inTurn(key, () => _send(key));
  }

  /// Brings this device and the account in line: on launch and at sign-in.
  /// Changes the API missed (a guest's whole list, at a first sign-in) are
  /// sent, then the account's list becomes this device's.
  static Future<void> sync() =>
      _syncing ??= _sync().whenComplete(() => _syncing = null);

  static Future<void>? _syncing;

  static Future<void> _sync() async {
    if (!TokenStorage.isAuthenticated) return;
    try {
      for (final key in _pending.toList()) {
        await _inTurn(key, () => _send(key));
      }
      final next = _byKey(await client.get(_base) as List<dynamic>);
      // A change the API has not taken yet stands over its list.
      for (final key in _pending) {
        final mine = entries.value[key];
        if (mine == null) {
          next.remove(key);
        } else {
          next[key] = mine;
        }
      }
      entries.value = next;
      await _store();
    } catch (error) {
      debugPrint('Could not sync the watchlist: $error');
    }
  }

  /// Sends [key]'s title as it stands here: kept in its category, or taken
  /// off. One the API turns down (not a title it knows) is not tried again.
  static Future<void> _send(String key) async {
    final entry = entries.value[key];
    try {
      if (entry == null) {
        await client.delete('$_base/$key');
      } else {
        await client.put('$_base/$key', {
          'category': entry.category.apiValue,
          'title': entry.film.title,
          'poster': entry.film.poster,
          'details': entry.film.toJson(),
        });
      }
      _pending.remove(key);
    } catch (error) {
      _pending.add(key);
      debugPrint('Could not save the watchlist change of $key: $error');
    }
    await _storePending();
  }

  /// The API calls for each title, one tap's after another's, so a quick
  /// keep, move and take-off end up in the account in that order.
  static final Map<String, Future<void>> _turns = {};

  static Future<void> _inTurn(String key, Future<void> Function() task) {
    final result = (_turns[key] ?? Future<void>.value()).then((_) => task());
    final done = result.then<void>((_) {}, onError: (_) {});
    _turns[key] = done;
    done.whenComplete(() {
      if (identical(_turns[key], done)) _turns.remove(key);
    });
    return result;
  }

  static void _sessionChanged() {
    final signedIn = TokenStorage.isAuthenticated;
    if (signedIn == _signedIn) return;
    _signedIn = signedIn;
    unawaited(signedIn ? sync() : signedOut());
  }

  /// The account's list leaves this device with the account. It stays in the
  /// account, and comes back at the next sign-in.
  static Future<void> signedOut() async {
    entries.value = const {};
    _pending = {};
    await _store();
  }

  /// Forgets the session listener and any sync in flight, for a test that
  /// starts over.
  @visibleForTesting
  static void debugReset() {
    TokenStorage.changes.removeListener(_sessionChanged);
    _syncing = null;
    _signedIn = false;
  }

  static Future<void> _store() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _entriesKey,
      jsonEncode([for (final entry in entries.value.values) entry.toJson()]),
    );
    await _storePending();
  }

  static Future<void> _storePending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_pendingKey, _pending.toList());
  }
}

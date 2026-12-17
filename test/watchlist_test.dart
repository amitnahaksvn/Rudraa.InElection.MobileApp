import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/watch/data/watch_next_repository.dart';
import 'package:in_election/features/watch/data/watchlist.dart';
import 'package:in_election/features/watch/presentation/watch_details_sheet.dart';
import 'package:in_election/features/watch/presentation/watchlist_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kantara = WatchFilm(
  id: 1,
  title: 'Kantara',
  date: '2022-09-30',
  provider: 'Prime Video',
  poster: 'https://x/k.jpg',
  language: 'kn',
  rating: 8.2,
  votes: 400,
  overview: 'A forest, a festival and a feud.',
  cast: ['Rishab Shetty', 'Sapthami Gowda'],
  trailer: 'AbCdEf12345',
);
const _panchayat = WatchFilm(
  id: 8,
  title: 'Panchayat',
  date: '2020-03-05',
  kind: 'tv',
  provider: 'Prime Video',
  poster: 'https://x/p.jpg',
);
const _scene = WatchFilm(
  id: 9,
  title: 'Scene',
  date: '2026-11-06',
  provider: 'Netflix',
);

/// The API as the watchlist sees it: the account's list, and what was put
/// and deleted where.
class _Api extends ApiClient {
  final List<Map<String, dynamic>> server;
  final puts = <String, Map<String, dynamic>>{};
  final deleted = <String>[];

  /// Fails every change while set, as a dropped connection would.
  bool down = false;

  _Api([List<Map<String, dynamic>>? server]) : server = server ?? [];

  @override
  Future<dynamic> get(String path) async => server;

  @override
  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    if (down) throw const ApiException(503, 'down');
    puts[path] = body;
    // Kept as the API keeps it, and listed so from then on.
    final [..., kind, id] = path.split('/');
    _drop(kind, id);
    server.add({
      'kind': kind,
      'id': int.parse(id),
      ...body,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
    return true;
  }

  @override
  Future<dynamic> delete(String path) async {
    if (down) throw const ApiException(503, 'down');
    deleted.add(path);
    final [..., kind, id] = path.split('/');
    _drop(kind, id);
    return true;
  }

  void _drop(String kind, String id) =>
      server.removeWhere((row) => row['kind'] == kind && '${row['id']}' == id);
}

Future<_Api> _reset({bool signedIn = false, _Api? api}) async {
  SharedPreferences.setMockInitialValues({});
  Watchlist.debugReset();
  await TokenStorage.init();
  if (signedIn) await TokenStorage.save('token', phoneNumber: '+911234567890');
  final client = api ?? _Api();
  Watchlist.client = client;
  await Watchlist.init();
  return client;
}

Future<void> _signIn() async {
  await TokenStorage.save('token', phoneNumber: '+911234567890');
  await Watchlist.sync();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() async {
    Watchlist.debugReset();
    await TokenStorage.clear();
  });

  test('A guest keeps, moves and takes off titles on the phone', () async {
    final api = await _reset();
    await Watchlist.put(_kantara, WatchCategory.want);
    await Watchlist.put(_panchayat, WatchCategory.watching);
    await Watchlist.put(_kantara, WatchCategory.watched);
    expect(Watchlist.categoryOf(_kantara), WatchCategory.watched);
    expect(Watchlist.categoryOf(_panchayat), WatchCategory.watching);
    expect(Watchlist.categoryOf(_scene), isNull);
    expect(api.puts, isEmpty, reason: 'a guest sends nothing');

    await Watchlist.init();
    expect(
      Watchlist.inCategory(WatchCategory.watched).single.film.cast,
      ['Rishab Shetty', 'Sapthami Gowda'],
      reason: 'kept, details and all, through a restart',
    );

    await Watchlist.remove(_kantara);
    expect(Watchlist.categoryOf(_kantara), isNull);
    expect(api.deleted, isEmpty);
  });

  test(
    'Signed in, each change reaches the API at the title\'s address',
    () async {
      final api = await _reset(signedIn: true);
      await Watchlist.put(_kantara, WatchCategory.want);
      await Watchlist.put(_panchayat, WatchCategory.watching);
      await Watchlist.remove(_kantara);

      expect(api.puts.keys, ['/api/Watchlist/movie/1', '/api/Watchlist/tv/8']);
      final kept = api.puts['/api/Watchlist/movie/1']!;
      expect(kept['category'], 'want');
      expect(kept['title'], 'Kantara');
      expect(kept['poster'], 'https://x/k.jpg');
      expect(
        (kept['details'] as Map)['overview'],
        'A forest, a festival and a feud.',
      );
      expect(api.puts['/api/Watchlist/tv/8']!['category'], 'watching');
      expect(api.deleted, ['/api/Watchlist/movie/1']);
    },
  );

  test('At sign-in a guest\'s list joins the account, and the account\'s comes '
      'to the phone', () async {
    await _reset();
    await Watchlist.put(_kantara, WatchCategory.want);
    final api = _Api([
      {
        'kind': 'tv',
        'id': 8,
        'category': 'watched',
        'title': 'Panchayat',
        'poster': 'https://x/p.jpg',
        'details': _panchayat.toJson(),
        'addedAt': '2026-12-01T10:00:00Z',
        'updatedAt': '2026-12-02T10:00:00Z',
      },
      // Not an entry: left out.
      {'kind': 'book', 'id': 3, 'category': 'want', 'title': 'A book'},
    ]);
    Watchlist.client = api;

    await _signIn();
    expect(api.puts.keys, ['/api/Watchlist/movie/1']);
    expect(Watchlist.categoryOf(_kantara), WatchCategory.want);
    expect(Watchlist.categoryOf(_panchayat), WatchCategory.watched);
    expect(Watchlist.entries.value.length, 2);
    expect(
      Watchlist.inCategory(WatchCategory.watched).single.film.provider,
      'Prime Video',
    );
  });

  test('A change the API missed is sent again at the next sync, and stands '
      'over the account\'s list until then', () async {
    final api = await _reset(signedIn: true);
    api.down = true;
    await Watchlist.put(_kantara, WatchCategory.watching);
    expect(api.puts, isEmpty);

    // Still down: the sync keeps the change on the phone.
    await Watchlist.sync();
    expect(Watchlist.categoryOf(_kantara), WatchCategory.watching);

    api.down = false;
    await Watchlist.sync();
    expect(api.puts['/api/Watchlist/movie/1']!['category'], 'watching');
  });

  test('Signing out takes the account\'s list off the phone; signing in '
      'brings it back', () async {
    final api = await _reset(signedIn: true);
    api.server.add({
      'kind': 'movie',
      'id': 9,
      'category': 'want',
      'title': 'Scene',
      'updatedAt': '2026-12-10T10:00:00Z',
    });
    await Watchlist.sync();
    expect(Watchlist.categoryOf(_scene), WatchCategory.want);
    // Kept without details, it still has its name.
    expect(Watchlist.inCategory(WatchCategory.want).single.film.title, 'Scene');

    await TokenStorage.clear();
    await Future<void>.delayed(Duration.zero);
    expect(Watchlist.entries.value, isEmpty);
    expect(api.deleted, isEmpty, reason: 'it stays in the account');

    await _signIn();
    expect(Watchlist.categoryOf(_scene), WatchCategory.want);
  });

  testWidgets('In a title\'s details, a tap keeps it in a category, another '
      'moves it, and a tap on its own takes it off', (tester) async {
    await _reset();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => WatchDetailsSheet.show(
                  context,
                  _kantara,
                  DateTime(2026, 12, 16),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Add to your watchlist'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watchlist-want')));
    await tester.pumpAndSettle();
    expect(Watchlist.categoryOf(_kantara), WatchCategory.want);
    expect(find.text('On your watchlist'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watchlist-watched')));
    await tester.pumpAndSettle();
    expect(Watchlist.categoryOf(_kantara), WatchCategory.watched);

    await tester.tap(find.byKey(const ValueKey('watchlist-watched')));
    await tester.pumpAndSettle();
    expect(Watchlist.categoryOf(_kantara), isNull);
    expect(find.text('Add to your watchlist'), findsOneWidget);
  });

  testWidgets('The watchlist shows a category at a time, with how many are '
      'in each, and a title opens its details', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _reset();
    await Watchlist.put(_kantara, WatchCategory.want);
    await Watchlist.put(_scene, WatchCategory.want);
    await Watchlist.put(_panchayat, WatchCategory.watched);

    await tester.pumpWidget(const MaterialApp(home: WatchlistPage()));
    await tester.pumpAndSettle();
    // A guest is told the list is on the phone until they sign in.
    expect(find.byKey(const ValueKey('watchlist-guest')), findsOneWidget);
    expect(find.text('Want to watch  2'), findsOneWidget);
    expect(find.text('Watching  0'), findsOneWidget);
    expect(find.text('Watched  1'), findsOneWidget);
    expect(find.text('Kantara'), findsOneWidget);
    expect(find.text('Scene'), findsOneWidget);
    expect(find.text('Film · 2022 · Prime Video'), findsOneWidget);
    expect(find.text('Panchayat'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('watchlist-tab-watched')));
    await tester.pumpAndSettle();
    expect(find.text('Panchayat'), findsOneWidget);
    expect(find.text('Series · 2020 · Prime Video'), findsOneWidget);
    expect(find.text('Kantara'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('watchlist-tab-watching')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('watchlist-empty')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watchlist-tab-want')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('watchlist-title-movie/1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('watch-details')), findsOneWidget);
    expect(find.text('A forest, a festival and a feud.'), findsOneWidget);
    expect(find.text('On your watchlist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

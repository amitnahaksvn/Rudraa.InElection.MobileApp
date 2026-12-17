import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:in_election/features/vitals/data/vitals_repository.dart';
import 'package:in_election/features/vitals/presentation/vitals_view.dart';
import 'package:in_election/features/watch/data/watch_links.dart';
import 'package:in_election/features/watch/data/watch_next_repository.dart';
import 'package:in_election/features/watch/presentation/watch_details_sheet.dart';
import 'package:in_election/features/watch/presentation/watch_next_view.dart';
import 'package:in_election/features/watch/presentation/watch_trailer.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wednesday 16 December 2026: Ray Gunn (Friday) and Call Me Bae's new season
/// (Thursday) are coming this week; the rest is out.
final _today = DateTime(2026, 12, 16, 10);

final _server = WatchNextData.parse({
  'theatres': [
    {
      'id': 1,
      'title': 'Dhurandhar',
      'date': '2026-12-05',
      'poster': 'https://x/p1.jpg',
      'backdrop': 'https://x/b1.jpg',
      'rating': 8.1,
      'votes': 120,
      'language': 'hi',
    },
    {
      'id': 2,
      'title': 'Tere Ishk Mein',
      'date': '2026-11-28',
      'poster': 'https://x/p2.jpg',
      'language': 'hi',
      'rating': 9.5,
      'votes': 2,
      'overview': 'A love story that turns into an obsession.',
      'tagline': 'Love, at any cost',
      'runtime': 169,
      'certificate': 'U/A 16+',
      'languages': ['Hindi', 'Punjabi'],
      'genres': ['Romance', 'Drama'],
      'cast': ['Dhanush', 'Kriti Sanon'],
      'directors': ['Aanand L. Rai'],
      'trailer': 'AbCdEf12345',
    },
  ],
  'ott': [
    {
      'id': 3,
      'title': 'Stranger Things',
      'date': '2026-12-10',
      'provider': 'Netflix',
      'poster': 'https://x/p3.jpg',
    },
    {
      'id': 6,
      'title': 'Ray Gunn',
      'date': '2026-12-18',
      'provider': 'Netflix',
      'poster': 'https://x/p6.jpg',
    },
  ],
  'episodes': [
    {
      'kind': 'tv',
      'id': 5,
      'title': 'Kireedam',
      'date': '2026-12-15',
      'provider': 'JioHotstar',
      'season': 1,
      'episode': 2,
      'poster': 'https://x/p5.jpg',
    },
    {
      'kind': 'tv',
      'id': 7,
      'title': 'Call Me Bae',
      'date': '2026-12-17',
      'provider': 'Prime Video',
      'season': 2,
      'episode': 1,
      'poster': 'https://x/p7.jpg',
    },
  ],
  'soon': [
    {
      'id': 4,
      'title': 'Avatar 3',
      'date': '2026-12-26',
      'poster': 'https://x/p4.jpg',
    },
    {'id': 'bad'},
  ],
  'trending': [
    {
      'kind': 'tv',
      'id': 8,
      'title': 'Panchayat',
      'date': '2020-03-05',
      'provider': 'Prime Video',
      'poster': 'https://x/p8.jpg',
      'rating': 8.2,
      'votes': 172,
      'language': 'hi',
    },
  ],
  'gems': [
    {
      'id': 9,
      'title': 'Meiyazhagan',
      'date': '2024-09-27',
      'provider': 'Netflix',
      'poster': 'https://x/p9.jpg',
      'rating': 8.3,
      'votes': 76,
      'language': 'ta',
    },
  ],
  'picks': [
    {
      'id': 1,
      'title': 'Dhurandhar',
      'date': '2026-12-05',
      'poster': 'https://x/p1.jpg',
      'backdrop': 'https://x/b1.jpg',
      'rating': 8.1,
      'votes': 120,
    },
  ],
});

Future<void> _show(WidgetTester tester, {ThemeData? theme}) async {
  final load = WatchNextRepository.load;
  WatchNextRepository.load = () async => _server;
  addTearDown(() => WatchNextRepository.load = load);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: const Scaffold(body: WatchNextView(topInset: 0)),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Puts a stand-in in place of YouTube's player, which needs a device's
/// WebView, and returns the keys of the trailers it started: one each time a
/// player is made, as a real one would start its trailer over.
List<String> _fakePlayer() {
  final started = <String>[];
  final player = WatchDetailsSheet.player;
  WatchDetailsSheet.player = (key) => _FakePlayer(key, started);
  addTearDown(() => WatchDetailsSheet.player = player);
  return started;
}

class _FakePlayer extends StatefulWidget {
  final String videoKey;
  final List<String> started;
  const _FakePlayer(this.videoKey, this.started);

  @override
  State<_FakePlayer> createState() => _FakePlayerState();
}

class _FakePlayerState extends State<_FakePlayer> {
  @override
  void initState() {
    super.initState();
    widget.started.add(widget.videoKey);
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}

Rect _rect(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

/// Scrolls the page to [title]'s card and taps it once the page is still (a
/// tap on a page still moving only stops it). The card's ink lies over its
/// name and takes the tap, so the name itself is not hit.
Future<void> _tapCard(WidgetTester tester, String title) async {
  await tester.scrollUntilVisible(
    find.text(title),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(title), warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    WatchNextView.clock = () => _today;
  });
  tearDown(() => WatchNextView.clock = DateTime.now);

  testWidgets('A chip shows its shelf alone', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _show(tester);
    expect(find.text('Top Picks This Week'), findsOneWidget);
    expect(find.text('This Week on OTT'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('watch-ott')));
    await tester.tap(find.byKey(const ValueKey('watch-ott')));
    await tester.pump();
    expect(find.text('This Week on OTT'), findsOneWidget);
    expect(find.text('Out now'), findsOneWidget);
    expect(find.text('Netflix · Dec 10'), findsOneWidget);
    // Coming this week, soonest first: a new season, then a film.
    expect(find.text('Coming this week'), findsOneWidget);
    expect(find.text('S2 E1 · Thu, Dec 17 · Prime Video'), findsOneWidget);
    expect(find.text('Fri, Dec 18 · Netflix'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Call Me Bae')).dx,
      lessThan(tester.getTopLeft(find.text('Ray Gunn')).dx),
    );
    expect(find.text('In Theatres Now'), findsNothing);
    expect(find.text('Avatar 3'), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('watch-episodes')));
    await tester.tap(find.byKey(const ValueKey('watch-episodes')));
    await tester.pump();
    expect(find.text('New Episodes'), findsOneWidget);
    expect(find.text('S1 E2 · JioHotstar'), findsOneWidget);
    expect(find.text('Call Me Bae'), findsNothing);
    expect(find.text('This Week on OTT'), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('watch-gems')));
    await tester.tap(find.byKey(const ValueKey('watch-gems')));
    await tester.pump();
    expect(find.text('Hidden Gems You May Have Missed'), findsOneWidget);
    expect(find.text('Tamil · Netflix'), findsOneWidget);
    expect(find.text('Trending in India'), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('watch-trending')));
    await tester.tap(find.byKey(const ValueKey('watch-trending')));
    await tester.pump();
    expect(find.text('Trending in India'), findsOneWidget);
    expect(find.text('Prime Video · Hindi'), findsOneWidget);
  });

  testWidgets('Picks show their stars; a rating from two votes is not shown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _show(tester);
    expect(find.byKey(const ValueKey('watch-picks-row')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('watch-picks-row')),
        matching: find.byType(WatchStars),
      ),
      findsOneWidget,
    );
    expect(find.text('8.1'), findsWidgets);
    expect(find.text('9.5'), findsNothing);
  });

  testWidgets('Tapping a title opens all its details', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _show(tester);
    await _tapCard(tester, 'Tere Ishk Mein');

    expect(find.byKey(const ValueKey('watch-details')), findsOneWidget);
    expect(find.text('Love, at any cost'), findsOneWidget);
    expect(find.text('U/A 16+'), findsOneWidget);
    expect(find.text('Film · 2026 · 2h 49m'), findsOneWidget);
    expect(find.text('Too few ratings yet'), findsOneWidget);
    expect(find.text('In cinemas since Nov 28'), findsOneWidget);
    expect(find.textContaining('Hindi, Punjabi'), findsOneWidget);
    expect(find.text('Romance'), findsOneWidget);
    expect(
      find.text('A love story that turns into an obsession.'),
      findsOneWidget,
    );
    expect(find.text('Dhanush, Kriti Sanon'), findsOneWidget);
    expect(find.text('Directed by'), findsOneWidget);
    expect(find.text('Aanand L. Rai'), findsOneWidget);
    expect(find.byKey(const ValueKey('watch-trailer')), findsOneWidget);
    expect(find.byKey(const ValueKey('watch-tmdb')), findsOneWidget);
    expect(find.byKey(const ValueKey('watch-on')), findsNothing);
    // No picture, so no play button on one: the trailer starts from its
    // button.
    expect(find.byKey(const ValueKey('watch-trailer-play')), findsNothing);
    expect(find.byKey(const ValueKey('watch-player')), findsNothing);

    // It plays here, at the top, in YouTube's player at 16:9, under the close
    // button rather than beneath it, with no link out to YouTube.
    final played = _fakePlayer();
    await tester.ensureVisible(find.byKey(const ValueKey('watch-trailer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('watch-trailer')));
    await tester.pumpAndSettle();
    expect(played, ['AbCdEf12345']);
    final screen = _rect(tester, 'watch-player');
    expect(screen.width, 402);
    expect(screen.height, closeTo(402 * 9 / 16, 0.01));
    expect(
      _rect(tester, 'watch-details-close').bottom,
      lessThanOrEqualTo(screen.top),
    );
    expect(find.text('Open in YouTube'), findsNothing);
    expect(screen.top, _rect(tester, 'watch-details').top + 48);
    expect(find.byKey(const ValueKey('watch-trailer')), findsNothing);
    expect(find.text('Love, at any cost'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('watch-details-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('watch-details')), findsNothing);
  });

  testWidgets(
    'A trailer plays from its picture, 200 high on a small phone, and stays '
    'at the top as the details scroll',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final played = _fakePlayer();
      const film = WatchFilm(
        id: 10,
        title: 'Lokah',
        date: '2026-08-28',
        provider: 'JioHotstar',
        poster: 'https://x/p10.jpg',
        backdrop: 'https://x/b10.jpg',
        overview: 'A woman with a secret arrives in Bengaluru.',
        cast: ['Kalyani Priyadarshan', 'Naslen'],
        directors: ['Dominic Arun'],
        trailer: 'XyZ_-123456',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () =>
                      WatchDetailsSheet.show(context, film, _today),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('watch-trailer-play')));
      await tester.pumpAndSettle();

      expect(played, ['XyZ_-123456']);
      final screen = _rect(tester, 'watch-player');
      expect(screen.width, 320);
      expect(screen.height, 200, reason: "16:9 is 180, under YouTube's 200");
      expect(
        _rect(tester, 'watch-details-close').bottom,
        lessThanOrEqualTo(screen.top),
      );
      expect(find.byKey(const ValueKey('watch-trailer-play')), findsNothing);

      // The first drag opens the sheet to the full screen; the next scrolls
      // the details.
      for (var drag = 0; drag < 2; drag++) {
        await tester.drag(find.text('Lokah'), const Offset(0, -150));
        await tester.pumpAndSettle();
      }
      final scrolled = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('watch-details')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrolled.position.pixels, greaterThan(0));
      expect(
        _rect(tester, 'watch-player').top,
        _rect(tester, 'watch-details').top + 48,
      );
      expect(_rect(tester, 'watch-player').height, 200);
      expect(played, ['XyZ_-123456'], reason: 'the trailer did not start over');
      expect(tester.takeException(), isNull);
    },
  );

  test('The trailer page names the app to YouTube and plays inline', () {
    final page = WatchTrailer.page('AbCdEf12345');
    expect(
      page,
      contains(
        'src="https://www.youtube.com/embed/AbCdEf12345'
        '?playsinline=1&amp;autoplay=1&amp;rel=0"',
      ),
    );
    expect(page, contains('referrerpolicy="strict-origin-when-cross-origin"'));
    expect(page, contains('allowfullscreen'));
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(WatchTrailer.appAddress, 'https://com.ampa.civix');
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(WatchTrailer.appAddress, 'https://in.civix.app');
  });

  test("A title's link is its service's search for it, at the address the "
      "service's website uses", () {
    Uri? link(String? service) => WatchLinks.of(
      WatchFilm(
        id: 1,
        title: 'Mr & Mrs Office',
        date: '2026-12-10',
        provider: service,
      ),
    );
    const words = 'Mr+%26+Mrs+Office';
    expect('${link('Netflix')}', 'https://www.netflix.com/search?q=$words');
    expect(
      '${link('Prime Video')}',
      'https://www.primevideo.com/search/ref=atv_nb_sug?ie=UTF8&phrase=$words',
    );
    expect(
      '${link('JioHotstar')}',
      'https://www.hotstar.com/in/explore?search_query=$words',
    );
    expect('${link('ZEE5')}', 'https://www.zee5.com/search?q=$words');
    expect(
      '${link('SonyLIV')}',
      'https://www.sonyliv.com/search?searchTerm=$words&q=$words',
    );
    expect('${link('aha')}', 'https://www.aha.video/search?q=$words');
    expect('${link('Apple TV')}', 'https://tv.apple.com/in/search?term=$words');
    expect(
      '${link('Amazon MX Player')}',
      'https://www.mxplayer.in/search?q=$words',
    );
    expect(
      '${link('ManoramaMAX')}',
      'https://www.manoramamax.com/search?q=$words',
    );
    expect(link(' netflix ')?.host, 'www.netflix.com');
    expect(link(null), isNull, reason: 'in cinemas');
    expect(link('Sun NXT'), isNull, reason: 'no search address for it');
  });

  testWidgets(
    "A streaming title's button opens its service's app, or the service's "
    'website on a phone without the app',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <(Uri, LaunchMode)>[];
      var hasApp = false;
      final launch = WatchDetailsSheet.launch;
      WatchDetailsSheet.launch = (url, mode) async {
        opened.add((url, mode));
        return hasApp || mode != LaunchMode.externalNonBrowserApplication;
      };
      addTearDown(() => WatchDetailsSheet.launch = launch);
      await _show(tester);
      await _tapCard(tester, 'Stranger Things');

      final link = Uri.parse(
        'https://www.netflix.com/search?q=Stranger+Things',
      );
      await tester.tap(find.text('Watch on Netflix'));
      await tester.pumpAndSettle();
      expect(opened, [
        (link, LaunchMode.externalNonBrowserApplication),
        (link, LaunchMode.externalApplication),
      ]);

      opened.clear();
      hasApp = true;
      await tester.tap(find.text('Watch on Netflix'));
      await tester.pumpAndSettle();
      expect(opened, [(link, LaunchMode.externalNonBrowserApplication)]);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('A series due this week says when, and where', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _show(tester);
    await _tapCard(tester, 'Call Me Bae');
    expect(find.text('S2 E1 · Streaming from Thu, Dec 17'), findsOneWidget);
    expect(find.text('Prime Video'), findsOneWidget);
    expect(find.text('Open in Prime Video'), findsOneWidget);
    expect(find.text('Not rated yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('watch-trailer')), findsNothing);
  });

  testWidgets('TMDB and JustWatch are credited under the films', (
    tester,
  ) async {
    await _show(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('watch-credits')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.bySemanticsLabel('TMDB'), findsOneWidget);
    expect(
      find.textContaining('not endorsed or certified by TMDB'),
      findsOneWidget,
    );
    expect(find.textContaining('JustWatch'), findsOneWidget);
  });

  testWidgets('Both pages lay out on a small phone, in both themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // No place: Vitals shows its ask page, which settles; a spinner would not.
    final locate = VitalsRepository.locate;
    VitalsRepository.locate = ({required ask}) async =>
        const VitalsPlace(PlaceStatus.denied);
    addTearDown(() => VitalsRepository.locate = locate);
    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      for (final page in const [
        VitalsView(topInset: 100),
        WatchNextView(topInset: 100),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(body: page),
          ),
        );
        // Vitals' ask page breathes for ever, so it is pumped, not settled.
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }
    }
  });

  group('from the server', () {
    final server = _server;

    test('films are read, and a broken one is left out', () {
      expect(server.theatres.map((f) => f.title), [
        'Dhurandhar',
        'Tere Ishk Mein',
      ]);
      expect(server.soon.map((f) => f.title), ['Avatar 3']);
      expect(server.ott.first.provider, 'Netflix');
      expect(server.ott.first.kind, 'movie');
      expect(server.ott.first.episodeLabel, isNull);
      expect(server.episodes.first.kind, 'tv');
      expect(server.episodes.first.episodeLabel, 'S1 E2');
      expect(server.theatres.last.wide, 'https://x/p2.jpg');
      expect(server.theatres.first.day, 'Dec 5');
      expect(WatchNextData.parse(null).isEmpty, isTrue);
      expect(
        WatchNextData.parse({
          'gems': [
            {'id': 1, 'title': 'A gem', 'date': '2024-01-05'},
          ],
        }).isEmpty,
        isFalse,
      );
    });

    test('each carries what its details show', () {
      final film = server.theatres.last;
      expect(film.length, '2h 49m');
      expect(film.shownRating, isNull, reason: 'two votes say little');
      expect(server.theatres.first.shownRating, 8.1);
      expect(film.languageNames, ['Hindi', 'Punjabi']);
      expect(server.gems.single.languageNames, ['Tamil']);
      expect(film.cast, ['Dhanush', 'Kriti Sanon']);
      expect(film.trailer, 'AbCdEf12345');
      expect(server.ott.first.trailer, isNull);
      // Only a YouTube key goes into the player's page.
      for (final key in ['abc123', '"><b>x</b>1234', 'AbCdEf12345/x']) {
        final film = WatchFilm.parse({
          'id': 1,
          'title': 'A film',
          'date': '2026-01-02',
          'trailer': key,
        })!;
        expect(film.trailer, isNull, reason: key);
      }
      expect(server.trending.single.tmdbUrl, 'https://www.themoviedb.org/tv/8');
      expect(server.ott.last.weekday, 'Fri, Dec 18');
      expect(server.ott.last.comingAfter(_today), isTrue);
      expect(server.ott.first.comingAfter(_today), isFalse);
      expect(server.episodes.first.comingAfter(_today), isFalse);
    });

    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      testWidgets(
        'the page and a sheet show them on a small phone, ${theme.brightness.name}',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _show(tester, theme: theme);
          expect(find.text('Dhurandhar'), findsWidgets);
          expect(find.text('Stranger Things'), findsOneWidget);
          expect(find.text('Netflix · Dec 10'), findsOneWidget);
          await tester.ensureVisible(find.byKey(const ValueKey('watch-soon')));
          await tester.tap(find.byKey(const ValueKey('watch-soon')));
          await tester.pump();
          expect(find.text('Avatar 3'), findsOneWidget);
          expect(find.text('Stranger Things'), findsNothing);

          await _tapCard(tester, 'Avatar 3');
          expect(
            find.text('In cinemas from Sat, Dec 26, 2026'),
            findsOneWidget,
          );
          await tester.drag(
            find.byKey(const ValueKey('watch-details')),
            const Offset(0, -500),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('with nothing from the server the page says so', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: WatchNextView(topInset: 0))),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('watch-nothing')), findsOneWidget);
      expect(find.text('In Theatres Now'), findsNothing);
    });
  });
}

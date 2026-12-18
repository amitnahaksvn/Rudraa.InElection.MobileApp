import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:in_election/features/vitals/data/vitals_repository.dart';
import 'package:in_election/features/vitals/presentation/vitals_view.dart';
import 'package:in_election/features/watch/data/watch_next_repository.dart';
import 'package:in_election/features/watch/presentation/watch_next_view.dart';

final _server = WatchNextData.parse({
  'theatres': [
    {
      'id': 1,
      'title': 'Dhurandhar',
      'date': '2026-12-05',
      'poster': 'https://x/p1.jpg',
      'backdrop': 'https://x/b1.jpg',
    },
    {
      'id': 2,
      'title': 'Tere Ishk Mein',
      'date': '2026-11-28',
      'poster': 'https://x/p2.jpg',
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
});

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('A chip shows its shelf alone', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final load = WatchNextRepository.load;
    WatchNextRepository.load = () async => _server;
    addTearDown(() => WatchNextRepository.load = load);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: WatchNextView(topInset: 0))),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('In Theatres Now'), findsOneWidget);
    expect(find.text('New on OTT'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watch-ott')));
    await tester.pump();
    expect(find.text('New on OTT'), findsOneWidget);
    expect(find.text('In Theatres Now'), findsNothing);
    expect(find.text('Avatar 3'), findsNothing);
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
      expect(server.ott.single.provider, 'Netflix');
      expect(server.theatres.last.wide, 'https://x/p2.jpg');
      expect(server.theatres.first.day, 'Dec 5');
      expect(WatchNextData.parse(null).isEmpty, isTrue);
    });

    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      testWidgets(
        'the page shows them on a small phone, ${theme.brightness.name}',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final load = WatchNextRepository.load;
          WatchNextRepository.load = () async => server;
          addTearDown(() => WatchNextRepository.load = load);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: const Scaffold(body: WatchNextView(topInset: 0)),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(find.text('Dhurandhar'), findsWidgets);
          expect(find.text('Stranger Things'), findsOneWidget);
          expect(find.text('Netflix · Dec 10'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('watch-soon')));
          await tester.pump();
          expect(find.text('Avatar 3'), findsOneWidget);
          expect(find.text('Stranger Things'), findsNothing);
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

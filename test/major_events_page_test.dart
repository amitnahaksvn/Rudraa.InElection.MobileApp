import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/major_events_page.dart';

const _brics = PulseEvent(
  incidentId: 'brics',
  name: 'BRICS Summit 2025',
  status: 'Upcoming',
  type: 'Summit',
  tagline: 'Stronger Together',
  actualStartDate: '2025-07-06',
  actualEndDate: '2025-07-07',
  details: {
    'category': 'Global Summit',
    'venue': 'Rio de Janeiro, Brazil',
    'highlights': [
      {'icon': 'globe', 'value': '32', 'label': 'Countries'},
    ],
    'didYouKnow': 'Formed in 2006.',
    'learnMoreUrl': 'https://example.test',
  },
);
const _tour = PulseEvent(
  incidentId: 'tour',
  name: 'PM Visit to Japan',
  status: 'Ongoing',
  type: 'Tour',
  actualStartDate: '2025-08-29',
  actualEndDate: '2025-09-02',
);
const _election = PulseEvent(
  incidentId: 'el',
  name: 'UP Election',
  status: 'Upcoming',
  type: 'StateElection',
);

Future<void> _open(
  WidgetTester tester,
  List<PulseEvent> events, {
  Size size = const Size(390, 700),
  List<PulseEvent> fileEvents = const [],
  bool news = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  PulseEvent.load = () async => events;
  PulseEvent.majorFile = () async => fileEvents;
  PulseEvent.news = (_) async => !news
      ? <NewsArticle>[]
      : [
          NewsArticle(
            id: 'n1',
            title: 'Leaders push for a more inclusive world',
            summary: 'Global leaders gather.',
            source: 'Reuters',
            url: '',
            category: 'News',
          ),
        ];
  // Fonts loaded before the first layout, not part way through it.
  await tester.runAsync(() async {
    for (final w in [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
    ]) {
      GoogleFonts.inter(fontWeight: w);
    }
    GoogleFonts.lora(fontWeight: FontWeight.w700);
    await GoogleFonts.pendingFonts();
  });
  await tester.pumpWidget(const MaterialApp(home: MajorEventsPage()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final size in const [Size(390, 700), Size(360, 640), Size(430, 932)]) {
    testWidgets(
      'Major Events draws the server\'s events at ${size.width.toInt()}x'
      '${size.height.toInt()}',
      (tester) async {
        await _open(tester, [_tour, _brics, _election], size: size);

        expect(find.text('Major Events'), findsOneWidget);
        // Coming up before under way; elections are not listed here.
        expect(find.text('BRICS Summit 2025'), findsOneWidget);
        expect(find.text('Global Summit'), findsOneWidget);
        expect(find.text('Jul 6–7, 2025'), findsOneWidget);
        expect(find.text('Rio de Janeiro, Brazil'), findsOneWidget);
        expect(find.text('UP Election'), findsNothing);
        // The other event is on a small card; its details fill the rest.
        expect(find.text('Other Key Events'), findsOneWidget);
        expect(find.text('PM Visit to Japan'), findsOneWidget);
        expect(find.text('Event Highlights'), findsOneWidget);
        expect(find.text('32'), findsOneWidget);
        expect(find.text('What’s Happening?'), findsOneWidget);
        expect(
          find.text('Leaders push for a more inclusive world'),
          findsOneWidget,
        );
        expect(find.text('Did You Know?'), findsOneWidget);
        expect(find.text('Formed in 2006.'), findsOneWidget);
        // The status tabs are hidden, and the page itself never scrolls.
        expect(find.text('Upcoming'), findsNothing);
        expect(find.byType(ListView), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('One event is shown at the top and a swipe moves to the next', (
    tester,
  ) async {
    await _open(tester, [_tour, _brics]);
    // Coming up first: BRICS is the card at the top, the tour is a small card.
    expect(find.text('BRICS Summit 2025'), findsOneWidget);
    expect(find.text('PM Visit to Japan'), findsOneWidget);

    await tester.fling(
      find.text('BRICS Summit 2025'),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();

    // The tour is now the one at the top; BRICS drops to a small card.
    expect(find.text('Aug 29 – Sep 2, 2025'), findsWidgets);
    expect(find.text('Other Key Events'), findsOneWidget);
    expect(find.text('BRICS Summit 2025'), findsOneWidget);
    expect(find.text('Event Highlights'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A card with no data is left out', (tester) async {
    await _open(tester, [_tour]);
    expect(find.text('PM Visit to Japan'), findsOneWidget);
    expect(find.text('Other Key Events'), findsNothing);
    expect(find.text('Event Highlights'), findsNothing);
    expect(find.text('Did You Know?'), findsNothing);
    expect(find.text('What’s Happening?'), findsOneWidget);
  });

  testWidgets('An event only the file has, not the server, is not listed', (
    tester,
  ) async {
    await _open(
      tester,
      [_election],
      fileEvents: [
        _brics,
        const PulseEvent(
          incidentId: 'own',
          name: 'Quad Summit',
          status: 'Upcoming',
          type: 'Summit',
          details: {
            'happening': {
              'title': 'Quad partners prepare',
              'summary': 'Officials finalise the agenda.',
              'source': 'ANI',
            },
          },
        ),
      ],
    );
    expect(find.text('BRICS Summit 2025'), findsNothing);
    expect(find.text('Quad Summit'), findsNothing);
    expect(find.text('No major events yet.'), findsOneWidget);
  });

  testWidgets('An event with no news of its own shows the one in its record', (
    tester,
  ) async {
    await _open(tester, [
      const PulseEvent(
        incidentId: 'own',
        name: 'Quad Summit',
        status: 'Upcoming',
        type: 'Summit',
        details: {
          'happening': {
            'title': 'Quad partners prepare',
            'summary': 'Officials finalise the agenda.',
            'source': 'ANI',
          },
        },
      ),
    ], news: false);
    expect(find.text('Quad partners prepare'), findsOneWidget);
    expect(find.text('Officials finalise the agenda.'), findsOneWidget);
  });

  testWidgets('With no events the page says so', (tester) async {
    await _open(tester, const []);
    expect(find.text('No major events yet.'), findsOneWidget);
  });
}

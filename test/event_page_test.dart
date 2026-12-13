import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';

PulseEvent _event({
  Map<String, dynamic> details = const {},
  String type = 'Tour',
}) => PulseEvent(
  incidentId: 'x',
  name: 'G20 Summit 2026',
  status: 'Upcoming',
  type: type,
  tagline: 'Stronger Partnership.',
  actualStartDate: '2026-12-13',
  actualEndDate: '2026-12-15',
  details: details,
);

Future<void> _open(WidgetTester tester, PulseEvent e, {Size? size}) async {
  tester.view.physicalSize = size ?? const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: EventPage(event: e)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PulseEvent.load = () async => [];
    PulseEvent.news = (_) async => [
      NewsArticle(
        id: 'n1',
        title: 'Leaders arrive in Miami',
        summary: '',
        source: 'Mint',
        url: '',
        category: 'News',
      ),
    ];
  });

  for (final size in const [Size(390, 844), Size(360, 640), Size(430, 932)]) {
    testWidgets('The event page draws every section at ${size.width.toInt()}', (
      tester,
    ) async {
      await _open(
        tester,
        _event(
          details: {
            'venue': 'Miami, USA',
            'highlights': [
              {'icon': 'globe', 'value': '16', 'label': 'Guests'},
            ],
            'agenda': [
              {'date': 'Dec 14, 2026', 'text': 'Summit'},
            ],
            'participants': [
              {'name': 'India', 'flag': '🇮🇳'},
            ],
          },
        ),
        size: size,
      );
      // The name heads the page, with no label or chip over it.
      expect(find.text('Major Events'), findsNothing);
      expect(find.textContaining('G20\nSummit'), findsOneWidget);
      expect(find.text('Miami, USA'), findsOneWidget);
      expect(find.text('Dec 13–15, 2026'), findsOneWidget);
      expect(find.text('Key Highlights'), findsOneWidget);
      expect(find.text('About the Event'), findsNothing);
      // The page itself never scrolls; only the updates row moves sideways.
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
        findsNothing,
      );
      expect(find.text('Event Agenda'), findsOneWidget);
      expect(find.text('Key Participants'), findsOneWidget);
      expect(find.text('Latest Developments'), findsOneWidget);
      expect(find.text('Leaders arrive in Miami'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A section the record has nothing for is left out', (
    tester,
  ) async {
    await _open(tester, _event());
    expect(find.text('Key Highlights'), findsNothing);
    expect(find.text('Event Agenda'), findsNothing);
    expect(find.text('Key Participants'), findsNothing);
    expect(find.text('Latest Developments'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (layout, headings) in const [
    (
      EventLayout.conflict,
      ['What is Happening', 'Timeline', 'Parties Involved'],
    ),
    (EventLayout.festival, ['Key Highlights', 'Key Dates']),
    (EventLayout.sports, ['Teams', 'Key Dates']),
  ]) {
    testWidgets('The ${layout.name} template draws its sections', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: EventPage(
            layout: layout,
            event: _event(
              details: const {
                'about': 'What it is.',
                'highlights': [
                  {'icon': 'star', 'value': '3', 'label': 'Days'},
                ],
                'agenda': [
                  {'date': 'Jan 1, 2027', 'text': 'Start'},
                ],
                'participants': [
                  {'name': 'India', 'flag': '🇮🇳'},
                ],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final heading in headings) {
        expect(find.text(heading), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A summit draws its own design from the record', (tester) async {
    await _open(
      tester,
      _event(
        type: 'Summit',
        details: {
          'venue': 'Miami, USA',
          'participants': [
            {'name': 'India', 'flag': '🇮🇳'},
          ],
          'moments': [
            {'date': '3 Dec 2026', 'text': 'A leader drops out'},
          ],
          'guests': [
            {'name': 'Spain', 'flag': '🇪🇸'},
          ],
          'focus': [
            {'icon': 'chip', 'label': 'AI & Technology'},
          ],
        },
      ),
    );
    expect(find.text('Key Focus Areas'), findsOneWidget);
    expect(find.text('AI &\nTechnology'), findsOneWidget);
    expect(find.text('Participating Countries  •  2'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Key Moments'), findsOneWidget);
    expect(find.text('A leader drops out'), findsOneWidget);
    expect(find.text('Spain'), findsOneWidget);
    expect(find.text('Latest Developments'), findsOneWidget);
    expect(find.text('Leaders arrive in Miami'), findsOneWidget);
    expect(find.text('Key Highlights'), findsNothing);
    // The page fits the screen; only its rows move sideways.
    expect(
      find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('See All on the timeline shows every moment', (tester) async {
    await _open(
      tester,
      _event(
        type: 'Summit',
        details: {
          'moments': [
            {'date': 'Dec 13', 'text': 'Ours'},
            {'date': 'Dec 12', 'text': 'Theirs'},
          ],
        },
      ),
    );
    await tester.tap(find.text('See All').last);
    await tester.pumpAndSettle();
    // Once on the page and once in the sheet.
    expect(find.text('Ours'), findsNWidgets(2));
    expect(find.text('Theirs'), findsNWidgets(2));
    expect(find.text('All stories of this event'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A budget or session opens the briefing layout', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: EventPage(
          layout: EventLayout.briefing,
          event: PulseEvent(
            incidentId: 'b',
            name: 'Union Budget 2027',
            status: 'Upcoming',
            type: 'UnionBudget',
            tagline: 'The Centre sets out its plans',
            details: {
              'about': 'The year\'s accounts.',
              'highlights': [
                {'icon': 'coins', 'value': 'Budget', 'label': '2027-28'},
              ],
              'focus': [
                {'icon': 'growth', 'label': 'Growth'},
              ],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Union\nBudget'), findsOneWidget);
    expect(find.text('Key Highlights'), findsOneWidget);
    expect(find.text('About the Union Budget'), findsOneWidget);
    expect(find.text('Key Focus Areas'), findsOneWidget);
    expect(find.text('Latest Developments'), findsOneWidget);
    expect(find.text('Follow for Live Updates'), findsOneWidget);
    expect(find.text('Event Agenda'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A page with no agenda lists the older stories', (tester) async {
    PulseEvent.news = (_) async => [
      for (var i = 1; i <= 4; i++)
        NewsArticle(
          id: 'n$i',
          title: 'Story $i',
          summary: '',
          source: 'Mint',
          url: '',
          category: 'News',
        ),
    ];
    await _open(tester, _event(type: 'Briefing'));
    expect(find.text('Earlier Updates'), findsOneWidget);
    // The two newest are already on screen as cards.
    expect(find.text('Story 1'), findsOneWidget);
    expect(find.text('Story 4'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dates are written out, with both years when they differ', (
    tester,
  ) async {
    for (final (from, to, expected, shown) in const [
      (null, null, '2027-02-01', 'Feb 1, 2027'),
      (null, null, '2027-02', 'Feb 2027'),
      ('2026-11-16', '2027-01-20', null, 'Nov 16, 2026 – Jan 20, 2027'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _open(
        tester,
        PulseEvent(
          incidentId: 'x',
          name: 'An Event',
          status: 'Upcoming',
          type: 'Festival',
          actualStartDate: from,
          actualEndDate: to,
          expectedDate: expected,
        ),
      );
      expect(find.text(shown), findsOneWidget);
    }
  });

  testWidgets('A story the record hides is not shown', (tester) async {
    await _open(
      tester,
      _event(
        details: {
          'hidden': ['n1'],
        },
      ),
    );
    expect(find.text('Leaders arrive in Miami'), findsNothing);
    expect(find.text('No updates yet.'), findsOneWidget);
  });
}

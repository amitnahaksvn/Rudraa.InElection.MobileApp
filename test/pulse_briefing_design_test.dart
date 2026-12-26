import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';

// The briefing design: every Pulse is five pages — cover, the topic's three
// pages, The Story So Far — in the dark navy and cyan of the reference
// screens, whatever its news holds. The news is folded into the pages; it
// never replaces them.

PulseEvent _event(
  String name,
  String type, {
  Map<String, dynamic> details = const {},
}) => PulseEvent(
  incidentId: 'x-$type',
  name: name,
  status: 'Upcoming',
  type: type,
  tagline: 'What it is about.',
  actualStartDate: '2026-12-21',
  actualEndDate: '2026-12-30',
  developments: 12,
  details: details,
);

Future<void> _open(
  WidgetTester tester,
  PulseEvent event, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: EventPage(event: event)));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _go(WidgetTester tester, int page) async {
  await tester.tap(find.byKey(ValueKey('pulse-dot-$page')));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SessionInfo.file = (_) async => null;
    PulseEvent.news = (_) async => [
      for (var i = 1; i <= 4; i++)
        NewsArticle(
          id: 'n$i',
          title: 'Development number $i',
          summary: '',
          source: 'Mint',
          url: '',
          category: 'News',
        ),
    ];
  });

  final cases = <(PulseEvent, String, List<String>)>[
    (
      _event(
        'Parliament Winter Session',
        'ParliamentSession',
        details: const {'venue': 'New Delhi'},
      ),
      'BRIEFING',
      ['Agenda', 'Key Issues', 'Decisions & Progress'],
    ),
    (
      _event(
        'Russia–Ukraine War',
        'Conflict',
        details: const {
          'venue': 'Russia & Ukraine',
          'participants': [
            {'name': 'Russia', 'flag': '🇷🇺'},
            {'name': 'Ukraine', 'flag': '🇺🇦'},
          ],
        },
      ),
      'Conflict',
      ['Background', 'Human Impact', 'Diplomacy & Outlook'],
    ),
    (
      _event('IPL 2027', 'Sports'),
      'SPORTS',
      ['Teams', 'Fixtures', 'Key Highlights'],
    ),
    (
      _event(
        'Nashik Kumbh Mela 2027',
        'Festival',
        details: const {'venue': 'Nashik, Maharashtra'},
      ),
      'Festival',
      ['The Significance', 'Important Dates', 'Visitor Information'],
    ),
    (
      _event(
        'PM Modi’s Canada Visit',
        'Tour',
        details: const {'venue': 'Toronto & Ottawa'},
      ),
      'Briefing',
      ['Background', 'Key Points', 'Outcomes & Impact'],
    ),
  ];

  for (final (event, badge, pages) in cases) {
    testWidgets('${event.name} is five briefing pages', (tester) async {
      await _open(tester, event);
      // The cover: badge, name, five dots.
      expect(find.text(badge), findsOneWidget);
      expect(find.textContaining(event.name.split(' ').first), findsWidgets);
      for (var i = 0; i < 5; i++) {
        expect(find.byKey(ValueKey('pulse-dot-$i')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('pulse-dot-5')), findsNothing);
      // The news is on the cover, folded in, not replacing the design.
      expect(find.text('Development number 1'), findsOneWidget);
      for (final (i, heading) in pages.indexed) {
        await _go(tester, i + 1);
        expect(find.text(heading), findsWidgets);
      }
      await _go(tester, 4);
      expect(find.text('The Story So Far'), findsOneWidget);
      expect(find.text('Latest'), findsOneWidget);
      expect(find.text('Key Points'), findsWidgets);
      expect(find.text('Development number 1'), findsOneWidget);
    });
  }

  testWidgets('IPL fixtures are awaited, never invented', (tester) async {
    await _open(tester, _event('IPL 2027', 'Sports'));
    await _go(tester, 1);
    expect(find.text('CSK'), findsOneWidget);
    expect(find.text('LSG'), findsOneWidget);
    await _go(tester, 2);
    expect(find.text('Fixtures awaited'), findsWidgets);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Results'), findsOneWidget);
  });

  testWidgets('Kumbh dates are awaited, never invented', (tester) async {
    await _open(tester, _event('Nashik Kumbh Mela 2027', 'Festival'));
    await _go(tester, 2);
    expect(find.text('Awaited'), findsWidgets);
    expect(find.text('Main bathing days'), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(360, 640), Size(430, 932)]) {
    testWidgets(
      'one screen a page at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        await _open(
          tester,
          _event('Parliament Winter Session', 'ParliamentSession'),
          size: size,
        );
        for (var page = 0; page < 5; page++) {
          await _go(tester, page);
          // No vertical scrolling at the reader's own text size.
          expect(
            find.byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            ),
            findsNothing,
          );
        }
      },
    );
  }

  testWidgets('a bare record still gets five pages', (tester) async {
    PulseEvent.news = (_) async => const [];
    await _open(tester, _event('Something New', 'Mystery'));
    expect(
      find.text('Stories will appear here as they are published.'),
      findsWidgets,
    );
    await _go(tester, 4);
    expect(find.text('The Story So Far'), findsOneWidget);
  });
}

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
      'GOVERNMENT',
      ['Agenda & Schedule', 'Bills & Key Debates', 'Decisions & Outcomes'],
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
      ['Itinerary', 'Key Meetings', 'Outcomes & Impact'],
    ),
    (
      _event('Union Budget 2027', 'UnionBudget'),
      'GOVERNMENT',
      [
        'Budget in Numbers',
        'Taxes & Your Wallet',
        'Sector Allocations & Impact',
      ],
    ),
    (
      _event('Census 2027', 'Briefing'),
      'GOVERNMENT',
      ['How It Works', 'Population & Data', 'Why It Matters'],
    ),
    (
      _event('India-US Trade Deal', 'Briefing'),
      'BRIEFING',
      ['Agenda', 'Key Issues', 'Decisions & Progress'],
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
        expect(find.text(heading), findsOneWidget);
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
    expect(find.text('Date: Awaited'), findsWidgets);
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
    expect(find.text('Illustrative'), findsWidgets);
    await _go(tester, 4);
    expect(find.text('The Story So Far'), findsOneWidget);
  });

  // The live topics, by the ids their own words are kept under, with records
  // as long as the longest of the live ones.
  final long = <String, dynamic>{
    'about':
        'A long account of what the topic is, who is part of it, and where it '
        'stands today, written over more lines than the page has room for.',
    'highlights': [
      {'icon': 'coins', 'value': '₹11,718 cr', 'label': 'Cost approved so far'},
      {'icon': 'people', 'value': '30 lakh', 'label': 'Field staff at work'},
      {'icon': 'globe', 'value': '16', 'label': 'Languages for the answers'},
    ],
    'agenda': [
      {'date': 'Dec 1, 2020', 'text': 'A step that was taken some time ago'},
      {'date': 'Jan 10, 2090', 'text': 'A step still ahead, in longer words'},
      {'date': 'Feb 9–28, 2090', 'text': 'Another step still ahead'},
    ],
    'moments': [
      {'date': '1 Dec 2020', 'text': 'Something that happened, told in full'},
    ],
    'outcomes': [
      'Trade agreement talks concluded',
      'Defence cooperation and classified-information pacts agreed',
      'Joint security task force on terrorism and organised crime set up',
    ],
  };
  final live = <String, (String, String)>{
    '6afb6744dd6f0ff7c88a096c': ('G20 Summit 2026', 'Summit'),
    '6ac8cebb305328a0b61ba0e3': ('Census 2027', 'Briefing'),
    '6ad6119c451965f7aeefad29': ('India-US Trade Deal', 'Briefing'),
    '6afa8117dd6f0ff7c8899427': ('Union Budget 2027', 'UnionBudget'),
    '6b12caa9475729c1404c91af': (
      'Parliament Winter Session 2026',
      'ParliamentSession',
    ),
    '6ac4f0485b4ee61143c80f51': ('Nashik Kumbh Mela 2027', 'Festival'),
    '6ad5629b451965f7aeefa375': ('Sabarimala Season 2026', 'Festival'),
    '6b01e0786e6b73dd07a6cf03': ('Magh Mela 2027', 'Festival'),
    '6b102f207e30e98d3a82774f': ('Russia-Ukraine War', 'Conflict'),
    '6afb1b20dd6f0ff7c889e82e': ('US-Iran Conflict', 'Conflict'),
    '6af3eb589f13e75fcaf2771f': ('IPL 2027', 'Sports'),
    '6ae460509a48d062ece80ff6': ('PM Modi’s Canada Visit 2026', 'Tour'),
  };
  PulseEvent topic(String id) => PulseEvent(
    incidentId: id,
    name: live[id]!.$1,
    status: 'Upcoming',
    type: live[id]!.$2,
    tagline: 'What it is about.',
    actualStartDate: '2026-12-21',
    actualEndDate: '2028-07-24',
    developments: 12,
    details: long,
  );

  for (final id in live.keys) {
    testWidgets('${live[id]!.$1} fits every screen', (tester) async {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(800, 1100),
      ]) {
        await _open(tester, topic(id), size: size);
        for (var page = 1; page < 5; page++) {
          await _go(tester, page);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('larger text scrolls, and overflows nowhere', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final id in live.keys) {
      await _open(tester, topic(id));
      for (var page = 1; page < 5; page++) {
        await _go(tester, page);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a row opens what there is to know about it', (tester) async {
    await _open(tester, topic('6b12caa9475729c1404c91af'));
    await _go(tester, 1);
    await tester.tap(find.text('Question Hour'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('See the full story'), findsOneWidget);
  });

  testWidgets('the two Houses have their own agenda', (tester) async {
    await _open(tester, topic('6b12caa9475729c1404c91af'));
    await _go(tester, 1);
    List<String?> rows() => [
      for (final t in tester.widgetList<Text>(find.byType(Text))) t.data,
    ];
    final lower = rows();
    await tester.tap(find.text('Rajya Sabha'));
    await tester.pumpAndSettle();
    expect(rows(), isNot(lower));
  });

  testWidgets('a team opens under its full name', (tester) async {
    await _open(tester, topic('6af3eb589f13e75fcaf2771f'));
    await _go(tester, 1);
    await tester.tap(find.text('CSK'));
    await tester.pumpAndSettle();
    expect(find.text('Chennai Super Kings'), findsOneWidget);
  });

  testWidgets('the record’s own words replace the app’s', (tester) async {
    await _open(
      tester,
      _event(
        'Russia–Ukraine War',
        'Conflict',
        details: const {
          'briefing': {
            'impact': [
              {'icon': 'people', 'title': 'From the server', 'text': 'Words.'},
            ],
          },
        },
      ),
    );
    await _go(tester, 2);
    expect(find.text('From the server'), findsOneWidget);
    expect(find.text('Displacement'), findsNothing);
  });

  testWidgets('what was only expected is not told as done', (tester) async {
    await _open(
      tester,
      _event(
        'Russia–Ukraine War',
        'Conflict',
        details: const {
          'moments': [
            {'date': '15 Dec 2020', 'text': 'Prisoner exchange due'},
            {'date': '11 Dec 2020', 'text': 'A short ceasefire is agreed'},
          ],
        },
      ),
    );
    await _go(tester, 4);
    expect(find.text('Prisoner exchange due'), findsNothing);
    expect(find.text('A short ceasefire is agreed'), findsOneWidget);
  });

  testWidgets('a session’s days leave out weekends and holidays', (
    tester,
  ) async {
    await _open(
      tester,
      _event('Parliament Winter Session', 'ParliamentSession'),
    );
    await _go(tester, 1);
    // 21–30 December 2026: a Friday holiday, then a weekend.
    expect(find.textContaining('Fri, 25 Dec'), findsNothing);
    expect(find.textContaining('Sat, 26 Dec'), findsNothing);
    expect(find.textContaining('Day '), findsNWidgets(3));
  });

  testWidgets('a session with no dates awaits its days', (tester) async {
    await _open(
      tester,
      const PulseEvent(
        incidentId: 'p',
        name: 'Parliament Budget Session',
        status: 'Upcoming',
        type: 'ParliamentSession',
      ),
    );
    await _go(tester, 1);
    expect(find.textContaining('Awaited'), findsNWidgets(3));
  });

  testWidgets('a session’s bills are counted by where they stand', (
    tester,
  ) async {
    SessionInfo.file = (_) async => const SessionInfo(
      bills: [
        (name: 'First Bill', status: 'Passed'),
        (name: 'Second Bill', status: 'Introduced'),
        (name: 'Third Bill', status: 'Passed'),
      ],
    );
    await _open(
      tester,
      _event('Parliament Winter Session', 'ParliamentSession'),
    );
    await _go(tester, 2);
    expect(find.text('Bill Status'), findsOneWidget);
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('First Bill'), findsOneWidget);
    expect(find.text('Second Bill'), findsNothing);
  });

  testWidgets('the coming Budget’s figures are awaited', (tester) async {
    await _open(tester, _event('Union Budget 2027', 'UnionBudget'));
    await _go(tester, 1);
    // Receipts, expenditure, deficit, and the chart's last year.
    expect(find.text('Awaited'), findsNWidgets(4));
    expect(find.text('53.5'), findsOneWidget);
    await _go(tester, 2);
    expect(find.text('Income tax slabs'), findsOneWidget);
    await tester.tap(find.text('Business Tax'));
    await tester.pumpAndSettle();
    expect(find.text('Corporate tax'), findsOneWidget);
  });

  testWidgets('the census tells the last count from the next', (tester) async {
    await _open(tester, _event('Census 2027', 'Briefing'));
    await _go(tester, 2);
    expect(find.text('2027 data awaited'), findsNWidgets(3));
    await tester.tap(find.text('Previous census'));
    await tester.pumpAndSettle();
    expect(find.text('121.1 crore'), findsOneWidget);
    expect(find.text('2027 data awaited'), findsNothing);
  });
}

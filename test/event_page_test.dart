import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_parts.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return ShareResult.unavailable;
  }
}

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

  testWidgets('Sharing a topic sends its line and a link that opens it', (
    tester,
  ) async {
    final previous = SharePlatform.instance;
    final fake = _FakeShare();
    SharePlatform.instance = fake;
    addTearDown(() => SharePlatform.instance = previous);
    await _open(tester, _event(details: const {}), size: const Size(390, 844));
    await tester.tap(find.byIcon(Icons.ios_share_rounded).first);
    await tester.pumpAndSettle();
    expect(fake.shared, hasLength(1));
    final text = fake.shared.single.text!;
    expect(text, contains('G20 Summit 2026'));
    expect(text, endsWith('/p/x'));
  });

  testWidgets('A failed load says so and can be asked for again', (
    tester,
  ) async {
    var down = true;
    PulseEvent.news = (_) async {
      if (down) throw Exception('server starting');
      return [
        NewsArticle(
          id: 'n1',
          title: 'Leaders arrive in Miami',
          summary: '',
          source: 'Mint',
          url: '',
          category: 'News',
        ),
      ];
    };
    await _open(tester, _event(details: const {}), size: const Size(390, 844));
    expect(find.text('No updates yet.'), findsNothing);
    down = false;
    await tester.tap(find.text('Could not load the stories. Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Leaders arrive'), findsWidgets);
  });

  test('a story list is asked for again before giving up', () async {
    var asked = 0;
    final answer = await PulseEvent.patiently(() async {
      if (++asked < 3) throw Exception('busy');
      return asked;
    }, waits: const [Duration.zero, Duration.zero]);
    expect(answer, 3);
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
      // The page itself never scrolls; only the moments move inside their box.
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
        findsOneWidget,
      );
      // The agenda is listed with the moments, not in a card of its own.
      expect(find.text('Key Moments'), findsOneWidget);
      expect(find.text('Event Agenda'), findsNothing);
      expect(find.text('Key Participants'), findsNothing);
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
    (EventLayout.conflict, ['Key Highlights', 'Key Moments']),
    (EventLayout.festival, ['Key Highlights', 'Key Moments']),
    (EventLayout.sports, ['Teams', 'Key Moments']),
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
      // The blocks no template draws any more.
      for (final gone in const [
        'What is Happening',
        'Parties Involved',
        'Follow for Live Updates',
      ]) {
        expect(find.text(gone), findsNothing);
      }
      expect(find.textContaining('About'), findsNothing);
      // Every page offers to subscribe and to share, and nothing else.
      expect(find.byKey(FollowStoryButton.buttonKey), findsOneWidget);
      expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A full page comes to rest, and does not keep resizing', (
    tester,
  ) async {
    for (final layout in EventLayout.values) {
      await _open(
        tester,
        _event(
          type: layout == EventLayout.tour ? 'Tour' : 'Festival',
          details: {
            'highlights': [
              for (var i = 0; i < 4; i++)
                {'icon': 'star', 'value': '$i', 'label': 'Days'},
            ],
            'agenda': [
              for (var i = 1; i < 7; i++) {'date': 'Jan $i', 'text': 'Step $i'},
            ],
            'moments': [
              for (var i = 1; i < 12; i++)
                {'date': '$i Dec', 'text': 'News $i'},
            ],
          },
        ),
        size: const Size(402, 874),
      );
      // Nothing asks for another frame once the page is up.
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('A summit draws its own design from the record', (tester) async {
    NewsArticle story(String id, String title, ArticleImpact impact) =>
        NewsArticle(
          id: id,
          title: title,
          summary: '',
          source: 'Mint',
          url: '',
          category: 'News',
          impact: impact,
        );
    PulseEvent.news = (_) async => [
      story('n2', 'A side event is announced', ArticleImpact.high),
      story('n1', 'Leaders arrive in Miami', ArticleImpact.critical),
    ];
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
    // The top story comes before a newer one that is not.
    expect(
      tester.getTopLeft(find.text('Leaders arrive in Miami')).dx,
      lessThan(tester.getTopLeft(find.text('A side event is announced')).dx),
    );
    expect(find.text('Key Highlights'), findsNothing);
    // Only the moments scroll downwards.
    expect(
      find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('A summit lists every moment, with no See All', (tester) async {
    await _open(
      tester,
      _event(
        type: 'Summit',
        details: {
          'moments': [
            for (var i = 1; i <= 14; i++)
              {'date': 'Dec $i', 'text': 'Moment $i'},
          ],
        },
      ),
    );
    expect(find.text('Moment 1'), findsOneWidget);
    expect(find.text('Moment 14'), findsOneWidget);
    // Only the stories keep theirs.
    expect(find.text('See All'), findsOneWidget);
    final title = tester.getTopLeft(find.text('Key Moments'));
    await tester.scrollUntilVisible(
      find.text('Moment 14'),
      200,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.vertical,
      ),
    );
    // The page itself has not moved.
    expect(tester.getTopLeft(find.text('Key Moments')), title);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A summit brings its stories five at a time', (tester) async {
    PulseEvent.news = (_) async => [
      for (var i = 1; i <= 12; i++)
        NewsArticle(
          id: 'n$i',
          title: 'Story $i',
          summary: '',
          source: 'Mint',
          url: '',
          category: 'News',
        ),
    ];
    await _open(tester, _event(type: 'Summit'));
    final row = find.byWidgetPredicate(
      (w) => w is ListView && w.scrollDirection == Axis.horizontal,
    );
    // Cards and the gaps between them.
    int cards() =>
        (tester.widget<ListView>(row).childrenDelegate.estimatedChildCount! +
            1) ~/
        2;
    expect(cards(), 5);
    await tester.scrollUntilVisible(
      find.descendant(of: row, matching: find.text('Story 12')),
      150,
      scrollable: find.descendant(of: row, matching: find.byType(Scrollable)),
    );
    expect(cards(), 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A summit shows its results above the moments', (tester) async {
    await _open(
      tester,
      _event(
        type: 'Summit',
        details: {
          'outcomes': ['A declaration was adopted'],
          'moments': [
            {'date': '12 Sep 2026', 'text': 'Leaders meet'},
          ],
        },
      ),
    );
    final result = tester.getTopLeft(find.text('A declaration was adopted'));
    expect(find.text('Summit Results'), findsOneWidget);
    expect(find.text('Key Moments'), findsOneWidget);
    expect(
      result.dy,
      lessThan(tester.getTopLeft(find.text('Leaders meet')).dy),
    );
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
    // The template has no About box, whatever the record says.
    expect(find.text('About the Union Budget'), findsNothing);
    // Left out, so the moments have its room.
    expect(find.text('Key Focus Areas'), findsNothing);
    expect(find.text('Latest Developments'), findsOneWidget);
    expect(find.text('Follow for Live Updates'), findsNothing);
    expect(find.text('Event Agenda'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A briefing page scrolls its moments inside their box', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: EventPage(
          event: PulseEvent(
            incidentId: 'w',
            name: 'Winter Session',
            status: 'Upcoming',
            type: 'ParliamentSession',
            details: {
              'agenda': [
                {'date': 'Dec 21, 2026', 'text': 'Opens'},
              ],
              'moments': [
                for (var i = 20; i > 0; i--)
                  {'date': '$i Dec 2026', 'text': 'Moment $i'},
              ],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Key Moments'), findsOneWidget);
    expect(find.text('Key Dates'), findsNothing);
    expect(find.text('Follow for Live Updates'), findsNothing);
    // Every moment is in the box, which scrolls while the page stays put.
    expect(find.text('Moment 1'), findsOneWidget);
    final top = tester.getTopLeft(find.text('Key Moments')).dy;
    final first = tester.getTopLeft(find.text('Moment 20')).dy;
    await tester.drag(find.text('Moment 19'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Moment 20')).dy, lessThan(first));
    expect(tester.getTopLeft(find.text('Key Moments')).dy, top);
    expect(tester.takeException(), isNull);
  });

  test('Agenda and moments make one list, newest first, no day twice', () {
    final (:title, :list) = pulseMoments(
      _event(
        details: {
          'agenda': [
            {'date': 'Dec 11', 'text': 'Visit opens'},
            {'date': 'Dec 14, 2026', 'text': 'Summit'},
            {'date': '2027', 'text': 'Next round'},
          ],
          'moments': [
            {'date': '12 Dec 2026', 'text': 'Talks'},
            {'date': '11 Dec 2026', 'text': 'Arrival'},
          ],
        },
      ),
      const [],
    );
    expect(title, 'Key Moments');
    expect(
      [for (final m in list) '${m.date}: ${m.text}'],
      [
        '2027: Next round',
        '14 Dec 2026: Summit',
        '12 Dec 2026: Talks',
        '11 Dec 2026: Arrival',
      ],
    );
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

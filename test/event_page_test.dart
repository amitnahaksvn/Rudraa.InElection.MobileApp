import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_parts.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

// The event page in the briefing design: five pages, cover first. The
// page-by-page design is covered by pulse_briefing_design_test; here are the
// behaviours the page kept — sharing, following, retrying its stories, its
// dates, and hiding the stories its record says do not belong.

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
    SessionInfo.file = (_) async => null;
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

  testWidgets('The cover offers to follow and to share', (tester) async {
    await _open(tester, _event());
    expect(find.byKey(FollowStoryButton.buttonKey), findsWidgets);
    expect(find.byIcon(Icons.ios_share_rounded), findsWidgets);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsNothing);
    expect(tester.takeException(), isNull);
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
    down = false;
    await tester.tap(find.text('Could not load the stories. Try again').first);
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
    testWidgets('The cover draws at ${size.width.toInt()}', (tester) async {
      await _open(
        tester,
        _event(
          type: 'Summit',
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
      expect(find.textContaining('G20', findRichText: true), findsWidgets);
      expect(find.text('Miami, USA'), findsOneWidget);
      expect(find.text('Dec 13 – 15, 2026'), findsOneWidget);
      // The news is on the last page.
      expect(find.text('Leaders arrive in Miami'), findsNothing);
      expect(find.byKey(const ValueKey('pulse-dot-4')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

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
    expect(
      find.text('Stories will appear here as they are published.'),
      findsWidgets,
    );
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
}

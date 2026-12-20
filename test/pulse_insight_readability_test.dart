import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/data/pulse_story.dart';
import 'package:in_election/features/pulse/data/static_pulses.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_templates.dart';
import 'package:in_election/features/pulse/presentation/pulse_view.dart';

PulseEvent _event({String name = 'Winter Session of Parliament'}) => PulseEvent(
  incidentId: 'insight',
  name: name,
  status: 'Ongoing',
  type: 'ParliamentSession',
  tagline: 'What Parliament is debating, and why it matters to you.',
  actualStartDate: '2026-12-01',
  actualEndDate: '2026-12-20',
  developments: 12,
  hasStory: true,
  details: const {
    'venue': 'New Delhi',
    'highlights': [
      {'icon': 'doc', 'value': '14', 'label': 'Bills listed'},
      {'icon': 'people', 'value': '543', 'label': 'Members'},
    ],
    'moments': [
      {'date': '1 Dec 2026', 'text': 'The session opened.'},
      {'date': '5 Dec 2026', 'text': 'A key bill was introduced.'},
    ],
  },
);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  bool dark = false,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PulseEvent.news = (_) async => const [];
  });

  testWidgets('Pulse detail reads as one insight card in both themes', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await _pump(tester, EventPage(event: _event()), dark: dark);
      expect(find.text('Winter Session of Parliament'), findsOneWidget);
      expect(
        find.text('What Parliament is debating, and why it matters to you.'),
        findsOneWidget,
      );
      expect(find.text('Read the story'), findsOneWidget);
      // One screen per page, no scrolling: highlights and moments are
      // pages to swipe to, not below a fold.
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
        findsNothing,
      );
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(find.text('Key Highlights'), findsOneWidget);
      expect(find.text('Bills listed'), findsOneWidget);
      // Developments (none here), then the moments page.
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(find.text('The session opened.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Pulse detail survives large text and a long headline', (
    tester,
  ) async {
    await _pump(
      tester,
      EventPage(
        event: _event(
          name:
              'A very long Pulse headline that keeps going well past one '
              'line on a narrow phone screen',
        ),
      ),
      textScale: 1.6,
      size: const Size(320, 640),
    );
    expect(find.textContaining('A very long Pulse headline'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -900),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Editorial insight card is readable with no photograph', (
    tester,
  ) async {
    final card = StoryCard.fromJson({
      'template': 'editorial',
      'kicker': 'Why it matters',
      'title': 'A headline with no photograph at all',
      'paragraphs': [
        'The short summary comes first, in words a reader can take in.',
        'Then the detail follows at a comfortable reading size.',
      ],
      'items': [
        {
          'icon': 'bolt',
          'title': 'Key point',
          'text': 'One scannable point, with room around it.',
        },
      ],
      'sources': ['Example News', 'Official record'],
    });
    for (final dark in [false, true]) {
      await _pump(
        tester,
        Scaffold(
          body: StoryTemplatePage(
            card: card,
            event: _event(),
            pad: EdgeInsets.zero,
            onExplore: () {},
          ),
        ),
        dark: dark,
        textScale: 1.4,
      );
      expect(find.text('A headline with no photograph at all'), findsOneWidget);
      expect(find.text('Key point'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -500),
      );
      await tester.pump();
      expect(find.text('Example News'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Pulse listing is the old photo mosaic', (tester) async {
    PulseEvent.load = () async => [
      _event(),
      const PulseEvent(
        incidentId: 'budget',
        name: 'Union Budget',
        status: 'Upcoming',
        type: 'UnionBudget',
        tagline: 'The numbers that shape the year ahead.',
      ),
    ];
    PulsePageContent.load = () async => const PulsePageContent(
      title: 'The',
      highlight: 'Pulse',
      subtitle: 'The stories shaping India, in short.',
    );
    addTearDown(() {
      PulseEvent.load = () async => const [];
      PulsePageContent.load = PulsePageContent.fetch;
    });
    await _pump(tester, const Scaffold(body: PulseView(onSoon: _noop)));
    // The lead card, then the mosaic: static explainers join after the
    // lead, in the old cards, and the server's events follow.
    expect(find.text('Winter Session of Parliament'), findsOneWidget);
    expect(find.text('Why are Indian trains always late?'), findsOneWidget);
    expect(find.text('What does an MP actually get paid?'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pump();
    // The mosaic breaks a two-word name over two lines.
    expect(find.textContaining('Union'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('The static train Pulse lists, opens and reads offline', (
    tester,
  ) async {
    PulseEvent.load = () async => [_event()];
    PulsePageContent.load = () async => const PulsePageContent(
      title: 'The',
      highlight: 'Pulse',
      subtitle: 'The stories shaping India, in short.',
    );
    addTearDown(() {
      PulseEvent.load = () async => const [];
      PulsePageContent.load = PulsePageContent.fetch;
    });
    await _pump(tester, const Scaffold(body: PulseView(onSoon: _noop)));
    expect(find.text('Why are Indian trains always late?'), findsOneWidget);
    await tester.tap(find.text('Why are Indian trains always late?'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The detail page, then its first editorial card.
    expect(find.text('Read the story'), findsOneWidget);
    await tester.tap(find.text('Read the story'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('always late'), findsWidgets);
    expect(StaticPulses.storyFor(StaticPulses.indianTrainsId), isNotNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Each template fits one screen with no scrolling', (
    tester,
  ) async {
    final trains = StaticPulses.storyFor(StaticPulses.indianTrainsId)!;
    final mp = StaticPulses.storyFor(StaticPulses.mpSalaryId)!;
    final pages = <StoryCard, String>{
      trains.cards[0]: 'Why are Indian trains always late?',
      mp.cards[0]: 'What an MP gets every month',
      trains.cards[1]: 'How one delay becomes many',
      trains.cards[2]: 'How a delay cascades',
    };
    for (final entry in pages.entries) {
      await _pump(
        tester,
        Scaffold(
          body: StoryTemplatePage(
            card: entry.key,
            event: _event(),
            pad: const EdgeInsets.only(top: 47, bottom: 86),
            onExplore: () {},
          ),
        ),
      );
      expect(find.text(entry.value), findsOneWidget);
      final headline = tester.widget<Text>(find.text(entry.value));
      expect(headline.style!.fontSize, lessThanOrEqualTo(28));
      // One screen: the template itself never scrolls at default text size.
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(tester.takeException(), isNull);
    }
    // The numbers split is computed from the figures, not hard-coded:
    // 1.24 + 0.87 + 0.75 lakh of the 2.86 lakh total.
    await _pump(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: mp.cards[0],
          event: _event(),
          pad: const EdgeInsets.only(top: 47, bottom: 86),
          onExplore: () {},
        ),
      ),
    );
    expect(find.text('43%'), findsOneWidget);
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('26%'), findsOneWidget);
    expect(find.text('+ ₹2,500'), findsOneWidget);
  });

  testWidgets('Templates still fit a compact phone on one screen', (
    tester,
  ) async {
    final trains = StaticPulses.storyFor(StaticPulses.indianTrainsId)!;
    final mp = StaticPulses.storyFor(StaticPulses.mpSalaryId)!;
    for (final card in [
      trains.cards[0],
      mp.cards[0],
      trains.cards[1],
      trains.cards[2],
    ]) {
      await _pump(
        tester,
        Scaffold(
          body: StoryTemplatePage(
            card: card,
            event: _event(),
            pad: const EdgeInsets.only(top: 24, bottom: 62),
            onExplore: () {},
          ),
        ),
        size: const Size(360, 640),
      );
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Large accessibility text scrolls instead of clipping', (
    tester,
  ) async {
    final trains = StaticPulses.storyFor(StaticPulses.indianTrainsId)!;
    await _pump(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: trains.cards[0],
          event: _event(),
          pad: const EdgeInsets.only(top: 47, bottom: 86),
          onExplore: () {},
        ),
      ),
      textScale: 1.6,
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
  testWidgets('Summit template stays one calm screen, even compact', (
    tester,
  ) async {
    final card = StoryCard.fromJson({
      'template': 'summit',
      'kicker': 'Global Summit · Miami, Florida, USA',
      'title': 'G20 Summit 2026',
      'paragraphs': [
        'World leaders meet in Miami, with India–US trade and global '
            'growth in focus.',
        'Prime Minister Modi attends at the invitation of President Trump.',
      ],
      'items': [
        {'icon': 'flag', 'title': '21st', 'text': 'G20 summit'},
        {'icon': 'people', 'title': '3', 'text': 'Sessions'},
        {'icon': 'globe', 'title': '16', 'text': 'Guest countries'},
      ],
      'focus': [
        {'icon': 'growth', 'label': 'Global Growth'},
        {'icon': 'handshake', 'label': 'Trade & Investment'},
        {'icon': 'bolt', 'label': 'Energy Security'},
        {'icon': 'chip', 'label': 'AI & Technology'},
        {'icon': 'people', 'label': 'Geopolitical Cooperation'},
      ],
      'participants': [
        for (final name in [
          'USA',
          'India',
          'China',
          'Russia',
          'UK',
          'France',
          'Germany',
          'Japan',
          'Italy',
          'Canada',
          'Brazil',
          'Mexico',
          'Argentina',
          'Australia',
          'Indonesia',
          'S. Korea',
          'Turkey',
          'Saudi Arabia',
          'EU',
          'African Union',
        ])
          {'name': name, 'flag': '🏳️'},
      ],
      'guests': [
        {'name': 'Egypt', 'flag': '🇪🇬'},
        {'name': 'Spain', 'flag': '🇪🇸'},
      ],
    });
    for (final size in [const Size(390, 844), const Size(360, 640)]) {
      await _pump(
        tester,
        Scaffold(
          body: StoryTemplatePage(
            card: card,
            event: _event(),
            pad: const EdgeInsets.only(top: 47, bottom: 86),
            onExplore: _noop,
          ),
        ),
        size: size,
      );
      final headline = tester.widget<Text>(find.text('G20 Summit 2026'));
      expect(headline.style!.fontSize, lessThanOrEqualTo(28));
      expect(find.text('Global Growth'), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(tester.takeException(), isNull);
    }
    // Large accessibility text scrolls instead of clipping.
    await _pump(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: card,
          event: _event(),
          pad: const EdgeInsets.only(top: 47, bottom: 86),
          onExplore: _noop,
        ),
      ),
      textScale: 1.6,
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Summit dashboard pages fit one screen, G20 data', (
    tester,
  ) async {
    PulseEvent.news = (_) async => [
      for (var i = 0; i < 9; i++)
        NewsArticle(
          id: '$i',
          title: 'Development number $i from the Miami summit',
          summary: 's',
          source: 'PTI',
          url: '',
          category: 'News',
        ),
    ];
    final g20 = PulseEvent(
      incidentId: 'g20',
      name: 'G20 Summit 2026',
      status: 'Ended',
      type: 'Summit',
      tagline:
          'World leaders meet in Miami, with India–US trade and global '
          'growth in focus.',
      actualStartDate: '2026-12-13',
      actualEndDate: '2026-12-15',
      developments: 91,
      details: {
        'category': 'Global Summit',
        'venue': 'Miami, Florida, USA',
        'about':
            'Leaders of the G20 meet in Miami under the US presidency. '
            'Prime Minister Modi attends at the invitation of '
            'President Trump.',
        'why':
            'The G20 brings together major economies. This year the US '
            'agenda centres on cutting regulation, secure and affordable '
            'energy, and AI and new technology.',
        'didYouKnow':
            'Prime Minister Modi is due in Miami on December 13 and '
            'leaves on December 15, at the invitation of President Trump.',
        'highlights': [
          {'icon': 'flag', 'value': '21st', 'label': 'G20 summit'},
          {'icon': 'people', 'value': '3', 'label': 'Sessions'},
          {'icon': 'globe', 'value': '16', 'label': 'Guest countries'},
        ],
        'focus': [
          {'icon': 'growth', 'label': 'Global Growth'},
          {'icon': 'handshake', 'label': 'Trade & Investment'},
          {'icon': 'bolt', 'label': 'Energy Security'},
          {'icon': 'chip', 'label': 'AI & Technology'},
          {'icon': 'people', 'label': 'Geopolitical Cooperation'},
        ],
        'participants': [
          for (var i = 0; i < 20; i++) {'name': 'Member $i', 'flag': '🏳️'},
        ],
        'guests': [
          for (var i = 0; i < 17; i++) {'name': 'Guest $i', 'flag': '🏳️'},
        ],
        'moments': [
          for (var i = 0; i < 15; i++)
            {'date': '$i Dec 2026', 'text': 'Moment number $i happened.'},
        ],
      },
    );
    for (final size in [const Size(390, 844), const Size(360, 640)]) {
      await _pump(tester, EventPage(event: g20), size: size);
      expect(find.text('G20 Summit 2026'), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
        findsNothing,
      );
      // Swipe through every dashboard page: why, agenda, developments,
      // the room and moments are pages, never a scroll.
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(PageView), const Offset(-380, 0));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('Moment number'), findsWidgets);
    }
  });

  testWidgets('Developments and moments chunk across one-screen pages', (
    tester,
  ) async {
    PulseEvent.news = (_) async => [
      for (var i = 0; i < 9; i++)
        NewsArticle(
          id: '$i',
          title: 'Update $i on the session',
          summary: 's',
          source: 'PTI',
          url: '',
          category: 'News',
        ),
    ];
    await _pump(tester, EventPage(event: _event()), size: const Size(360, 640));
    expect(find.byType(SingleChildScrollView), findsNothing);
    // Hero, highlights, then developments pages of four.
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('Latest Developments'), findsOneWidget);
    expect(find.text('Update 0 on the session'), findsOneWidget);
    expect(find.text('Update 4 on the session'), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('Update 4 on the session'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}

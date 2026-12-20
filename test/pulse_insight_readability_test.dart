import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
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

  testWidgets('Pulse detail is the old dashboard page in both themes', (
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
      expect(find.text('Key Highlights'), findsOneWidget);
      expect(find.text('Bills listed'), findsOneWidget);
      // On the old page the moments scroll inside their own box.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -700),
      );
      await tester.pump();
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
      expect(headline.style!.fontSize, lessThanOrEqualTo(30));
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
      expect(headline.style!.fontSize, lessThanOrEqualTo(30));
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

  testWidgets('Every summit insight variant fits one screen', (tester) async {
    final event = PulseEvent(
      incidentId: 'g20',
      name: 'G20 Summit 2026',
      status: 'Ended',
      type: 'Summit',
      tagline: 'World leaders meet in Miami.',
      actualStartDate: '2026-12-13',
      actualEndDate: '2026-12-15',
      details: const {'venue': 'Miami, Florida, USA'},
    );
    final cards = [
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'cover',
        title: 'G20 Summit 2026',
        paragraphs: ['World leaders meet in Miami.', 'Trade in focus.'],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'why',
        title: 'Why it matters',
        paragraphs: [
          'The G20 brings together major economies.',
          'Cutting regulation, secure energy and AI lead the agenda.',
        ],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'numbers',
        title: 'In numbers',
        items: [
          StoryItem(icon: 'flag', title: '21st', text: 'G20 summit'),
          StoryItem(icon: 'people', title: '3', text: 'Sessions'),
          StoryItem(icon: 'globe', title: '16', text: 'Guest countries'),
        ],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'agenda',
        title: 'On the agenda',
        focus: [
          StoryItem(icon: 'growth', title: 'Global Growth', text: ''),
          StoryItem(icon: 'bolt', title: 'Energy Security', text: ''),
          StoryItem(icon: 'chip', title: 'AI & Technology', text: ''),
        ],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'india',
        title: 'The India angle',
        paragraphs: ['India–US trade and global growth in focus.'],
        items: [
          StoryItem(
            icon: 'done',
            title: '8 Dec 2026',
            text: 'Envoy hints at a development before Modi’s visit.',
          ),
          StoryItem(
            icon: 'done',
            title: '10 Dec 2026',
            text: 'Modi’s four-nation tour announced.',
          ),
          StoryItem(
            icon: 'done',
            title: '10 Dec 2026',
            text: 'Rubio rules out an India–US trade deal announcement.',
          ),
          StoryItem(
            icon: 'done',
            title: '13 Dec 2026',
            text: 'PM Modi arrives in Miami from Ottawa.',
          ),
          StoryItem(
            icon: 'done',
            title: '13 Dec 2026',
            text: 'Trump confirms he will meet Modi on the sidelines.',
          ),
        ],
      ),
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'participants',
        title: 'The participants',
        paragraphs: const ['20 participants listed in the record.'],
        participants: [
          for (var i = 0; i < 20; i++) (name: 'Member $i', flag: '🏳️'),
        ],
      ),
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'guests',
        title: 'The guests',
        paragraphs: const [
          '17 guests listed in the record.',
          'The highlight says 16 guest countries invited by the US; '
              'the guest list itself names 17.',
        ],
        guests: [for (var i = 0; i < 17; i++) (name: 'Guest $i', flag: '🏳️')],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'moments',
        title: 'Key moments',
        items: [
          StoryItem(
            icon: 'done',
            title: 'Nov 2025',
            text: 'US says South Africa will not be invited.',
          ),
          StoryItem(
            icon: 'done',
            title: 'Dec 2025',
            text: 'The US takes over the presidency.',
          ),
          StoryItem(
            icon: 'done',
            title: '3 Dec 2026',
            text: 'Saudi Crown Prince to skip.',
          ),
          StoryItem(
            icon: 'done',
            title: '4 Dec 2026',
            text: 'Putin seen likely to stay away.',
          ),
          StoryItem(
            icon: 'done',
            title: '8 Dec 2026',
            text: 'Envoy hints at a major development.',
          ),
        ],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'developments',
        title: 'Latest developments',
        kicker: '16 Dec 2026',
        items: [
          StoryItem(
            icon: '',
            title: 'Modi Urges G20 Cooperation on Crisis Response',
            text:
                'Addressing the second day of the G20 Summit in Miami, '
                'Prime Minister Narendra Modi urged member countries '
                'to cooperate on crisis response and global growth.',
          ),
          StoryItem(
            icon: '',
            title: 'Prime Minister Narendra Modi invites G20 members',
            text:
                'Prime Minister Narendra Modi has invited G20 member '
                'countries to participate in a new initiative '
                'announced on the summit sidelines in Miami.',
          ),
          StoryItem(
            icon: '',
            title: 'Leaders back secure and affordable energy',
            text:
                'The summit statement backed secure and affordable '
                'energy, resilient supply chains and cooperation on '
                'artificial intelligence and new technology.',
          ),
        ],
        sources: ['News18', 'X.com'],
      ),
      const StoryCard(
        template: StoryTemplate.summit,
        variant: 'closing',
        title: 'Found this insightful?',
        paragraphs: ['World leaders meet in Miami.'],
      ),
    ];
    for (final size in [const Size(390, 844), const Size(360, 640)]) {
      for (final card in cards) {
        await _pump(
          tester,
          Scaffold(
            body: StoryTemplatePage(
              card: card,
              event: event,
              pad: const EdgeInsets.only(top: 47, bottom: 86),
              onExplore: _noop,
              onShare: _noop,
            ),
          ),
          size: size,
        );
        expect(
          find.byType(SingleChildScrollView),
          findsNothing,
          reason: '${card.variant} at $size',
        );
        expect(tester.takeException(), isNull, reason: '${card.variant}');
      }
    }
  });
}

void _noop() {}

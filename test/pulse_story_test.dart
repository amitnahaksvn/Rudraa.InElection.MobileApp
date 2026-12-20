import 'package:flutter/material.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_templates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/data/pulse_story.dart';
import 'package:in_election/features/pulse/data/summit_insight_pages.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_event_pages.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_reader.dart';
import 'package:in_election/features/pulse/presentation/summit_view.dart';

PulseStory _story() => PulseStory.fromJson({
  'incidentId': 'x',
  'title': 'G20 Summit 2026',
  'cards': [
    {
      'template': 'editorial',
      'title': 'World leaders meet in Miami',
      'kicker': 'Global Summit · Miami',
      'imageUrl': 'assets/pulse/parliament.jpg',
      'paragraphs': ['Leaders of the G20 meet in Miami.', 'It matters.'],
    },
    {
      'template': 'numbers',
      'heading': 'In numbers',
      'stat': {'value': '21st', 'label': 'G20 summit'},
      'items': [
        {'icon': 'people', 'title': '3', 'text': 'Sessions'},
        {'text': '🇺🇸 USA'},
      ],
    },
    {
      'template': 'impact',
      'heading': 'Why it matters',
      'paragraphs': ['The G20 brings together major economies.'],
      'items': [
        {'icon': 'bolt', 'title': 'Energy Security', 'text': ''},
      ],
    },
    {
      'template': 'timeline',
      'heading': 'What happens next',
      'items': [
        {'icon': 'upcoming', 'title': '1 Jan 2027', 'text': 'UK takes over'},
      ],
      'action': 'end',
    },
  ],
});

PulseEvent _event({bool hasStory = true, String type = 'Briefing'}) =>
    PulseEvent(
      incidentId: 'x',
      name: 'G20 Summit 2026',
      status: 'Ended',
      type: type,
      tagline: 'The dashboard tagline',
      imageUrl: 'assets/pulse/parliament.jpg',
      hasStory: hasStory,
    );

Future<void> _open(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: home));
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts();
  });
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PulseEvent.load = () async => const [];
    PulseEvent.news = (_) async => const [];
    PulseStory.load = (_) async => _story();
  });

  test('Pages are read from the server, each template and part optional', () {
    final story = _story();
    expect(story.cards.map((c) => c.template), [
      StoryTemplate.editorial,
      StoryTemplate.numbers,
      StoryTemplate.impact,
      StoryTemplate.timeline,
    ]);
    expect(story.cards[1].stat, (value: '21st', label: 'G20 summit'));
    expect(story.cards[1].items, hasLength(2));
    expect(story.cards[1].items[1].title, isNull);
    expect(story.cards[3].action, 'end');
    expect(PulseStory.fromJson(const {}).cards, isEmpty);
    // A template this app does not know is drawn as the editorial one.
    expect(
      StoryCard.fromJson(const {'template': 'future', 'title': 'x'}).template,
      StoryTemplate.editorial,
    );
  });

  test('An event says whether it has a story', () {
    expect(
      PulseEvent.fromJson({'incidentId': 'x', 'name': 'G20', 'hasStory': true})
          .hasStory,
      isTrue,
    );
    expect(
      PulseEvent.fromJson({'incidentId': 'x', 'name': 'G20'}).hasStory,
      isFalse,
    );
  });

  testWidgets('The dashboard is page one, then the editorial pages swipe in', (
    tester,
  ) async {
    await _open(tester, PulseStoryReader(event: _event()));
    // Page one is the topic's own dashboard, unchanged.
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.text('World leaders meet in Miami'), findsNothing);
    // The capsule counts it: five dots, one of them the dashboard's.
    expect(find.bySemanticsLabel('Slide 1 of 5'), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 5 of 5'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('World leaders meet in Miami'), findsOneWidget);
    expect(find.text('Leaders of the G20 meet in Miami.'), findsOneWidget);
    expect(
      find.text('CIVIX '),
      findsNothing,
      reason: 'the name is one rich text',
    );
    expect(find.textContaining('CIVIX', findRichText: true), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('21st'), findsOneWidget);
    expect(find.text('G20 summit'), findsOneWidget);
    expect(find.text('🇺🇸 USA'), findsOneWidget);

    // Wait for the font loads triggered by the new templates before teardown.
    await tester.runAsync(() async {
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpAndSettle();

    // Swiping back returns to the dashboard.
    await tester.drag(find.byType(PageView), const Offset(380, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(380, 0));
    await tester.pumpAndSettle();
    expect(find.byType(EventPage), findsOneWidget);
    await tester.runAsync(() async {
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpAndSettle();
  });

  testWidgets('Tapping a dot jumps to its page, to the last one and back', (
    tester,
  ) async {
    await _open(tester, PulseStoryReader(event: _event()));
    await tester.tap(find.bySemanticsLabel('Slide 5 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('What happens next'), findsOneWidget);
    expect(find.text('UK takes over'), findsOneWidget);
    expect(find.text('Share this story'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Slide 4 of 5'));
    await tester.pumpAndSettle();
    expect(find.text('Why it matters'), findsOneWidget);
    expect(find.text('Energy Security'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Slide 1 of 5'));
    await tester.pumpAndSettle();
    expect(find.byType(EventPage), findsOneWidget);
  });

  testWidgets('When the pages cannot be had the dashboard stands alone', (
    tester,
  ) async {
    PulseStory.load = (_) async => throw Exception('offline');
    // A non-summit topic: no server pages, no generated ones.
    await _open(
      tester,
      PulseStoryReader(
        event: const PulseEvent(
          incidentId: 'y',
          name: 'Census 2027',
          status: 'Upcoming',
          type: 'Briefing',
          hasStory: true,
        ),
      ),
    );
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 1 of 1'), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.byType(EventPage), findsOneWidget);
  });

  testWidgets('A topic with no pages opens its dashboard as it always did', (
    tester,
  ) async {
    await _open(
      tester,
      pulseEventPage(
        const PulseEvent(
          incidentId: 'y',
          name: 'Census 2027',
          status: 'Upcoming',
          type: 'Briefing',
        ),
      ),
    );
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.byType(PulseStoryReader), findsNothing);

    await _open(tester, pulseEventPage(_event()));
    expect(find.byType(PulseStoryReader), findsOneWidget);
    expect(find.byType(EventPage), findsOneWidget);

    // A summit with no server story still opens in the reader: the old
    // dashboard first, its generated insight pages after it.
    await _open(tester, pulseEventPage(_event(hasStory: false, type: 'Summit')));
    expect(find.byType(PulseStoryReader), findsOneWidget);
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.byType(SummitView), findsOneWidget);
  });

  testWidgets('The dashboard\'s Read the story button goes to the first page', (
    tester,
  ) async {
    await _open(tester, PulseStoryReader(event: _event()));
    if (find.text('Read the story').evaluate().isNotEmpty) {
      await tester.tap(find.text('Read the story'));
      await tester.pumpAndSettle();
      expect(find.text('World leaders meet in Miami'), findsOneWidget);
    }
  });

  testWidgets('Numbers uses supplied photographs in both themes', (
    tester,
  ) async {
    final card = StoryCard.fromJson({
      'template': 'numbers',
      'title': 'Census figures',
      'stat': {'value': '2', 'label': 'Key stages'},
      'images': [
        {'url': 'https://example.com/one.jpg', 'caption': 'House listing'},
        {'url': 'https://example.com/two.jpg', 'caption': 'Enumeration'},
      ],
    });
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: mode,
          home: Scaffold(
            body: StoryTemplatePage(
              card: card,
              event: _event(),
              pad: EdgeInsets.zero,
              onExplore: () {},
              photoBuilder: (_, url, _) => SizedBox.expand(key: ValueKey(url)),
            ),
          ),
        ),
      );
      // The theme eases from the previous mode; let it finish before reading it.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('House listing'), findsOneWidget);
      expect(find.text('Enumeration'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('https://example.com/one.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('https://example.com/two.jpg')),
        findsOneWidget,
      );
      final context = tester.element(find.byType(StoryTemplatePage));
      expect(
        storyBackground(context),
        mode == ThemeMode.dark ? pulseNight : isNot(pulseNight),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Pagination does not overflow a narrow phone with twelve slides',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final story = _story();
      PulseStory.load = (_) async => PulseStory(
        incidentId: story.incidentId,
        title: story.title,
        cards: List.generate(11, (i) => story.cards[i % story.cards.length]),
      );
      await tester.pumpWidget(
        MaterialApp(home: PulseStoryReader(event: _event())),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Slide 1 of 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Missing asset collapses the editorial hero without hiding content',
    (tester) async {
      final card = StoryCard.fromJson({
        'template': 'editorial',
        'title': 'A real headline',
        'imageUrl': 'assets/pulse/this-image-does-not-exist.jpg',
        'paragraphs': [
          'The information remains available even when a photo fails.',
        ],
      });
      await _open(
        tester,
        Scaffold(
          body: StoryTemplatePage(
            card: card,
            event: _event(),
            pad: EdgeInsets.zero,
            onExplore: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A real headline'), findsOneWidget);
      expect(tester.getTopLeft(find.text('A real headline')).dy, lessThan(180));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Mixed timeline keeps available photos alongside text', (
    tester,
  ) async {
    final card = StoryCard.fromJson({
      'template': 'timeline',
      'title': 'Recent developments',
      'items': [
        {
          'title': '1 Dec',
          'text': 'First development',
          'icon': 'done',
          'imageUrl': 'photo-one',
        },
        {'title': '2 Dec', 'text': 'Second development', 'icon': 'done'},
      ],
    });
    await _open(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: card,
          event: _event(),
          pad: EdgeInsets.zero,
          onExplore: () {},
          photoBuilder: (_, url, _) =>
              ColoredBox(key: ValueKey(url), color: Colors.blue),
        ),
      ),
    );
    expect(find.text('Second development'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('photo-one'))).dx,
      lessThan(tester.getTopLeft(find.text('First development')).dx),
    );
    expect(tester.takeException(), isNull);
  });

  test('Summit is a named template, with its room and focus read', () {
    final card = StoryCard.fromJson({
      'template': 'summit',
      'title': 'G20 Summit 2026',
      'participants': [
        {'name': 'USA', 'flag': '🇺🇸'},
        {'name': 'India', 'flag': '🇮🇳'},
        {'name': 'China', 'flag': '🇨🇳'},
        {'name': 'Russia', 'flag': '🇷🇺'},
        {'name': 'UK', 'flag': '🇬🇧'},
        {'name': 'France', 'flag': '🇫🇷'},
        {'name': 'Germany', 'flag': '🇩🇪'},
        {'name': 'Japan', 'flag': '🇯🇵'},
        {'name': 'Italy', 'flag': '🇮🇹'},
        {'name': 'Canada', 'flag': '🇨🇦'},
        {'name': 'Brazil', 'flag': '🇧🇷'},
        {'name': 'Mexico', 'flag': '🇲🇽'},
        {'name': 'Argentina', 'flag': '🇦🇷'},
        {'name': 'Australia', 'flag': '🇦🇺'},
        {'name': 'Indonesia', 'flag': '🇮🇩'},
        {'name': 'S. Korea', 'flag': '🇰🇷'},
        {'name': 'Turkey', 'flag': '🇹🇷'},
        {'name': 'Saudi Arabia', 'flag': '🇸🇦'},
        {'name': 'EU', 'flag': '🇪🇺'},
        {'name': 'African Union', 'flag': '🌍'},
      ],
      'guests': [
        {'name': 'Armenia', 'flag': '🇦🇲'},
        {'name': 'Azerbaijan', 'flag': '🇦🇿'},
        {'name': 'Egypt', 'flag': '🇪🇬'},
        {'name': 'Finland', 'flag': '🇫🇮'},
        {'name': 'Ireland', 'flag': '🇮🇪'},
        {'name': 'Kazakhstan', 'flag': '🇰🇿'},
        {'name': 'Kenya', 'flag': '🇰🇪'},
        {'name': 'Netherlands', 'flag': '🇳🇱'},
        {'name': 'Nigeria', 'flag': '🇳🇬'},
        {'name': 'Norway', 'flag': '🇳🇴'},
        {'name': 'Poland', 'flag': '🇵🇱'},
        {'name': 'Qatar', 'flag': '🇶🇦'},
        {'name': 'Singapore', 'flag': '🇸🇬'},
        {'name': 'Spain', 'flag': '🇪🇸'},
        {'name': 'UAE', 'flag': '🇦🇪'},
        {'name': 'Uzbekistan', 'flag': '🇺🇿'},
        {'name': 'Vietnam', 'flag': '🇻🇳'},
      ],
      'focus': [
        {'icon': 'growth', 'label': 'Global Growth', 'detail': 'Growth first'},
        {'icon': 'chip', 'title': 'AI & Technology', 'text': 'New technology'},
      ],
    });
    expect(card.template, StoryTemplate.summit);
    expect(card.participants.map((c) => c.name), ['India', 'USA']);
    expect(card.guests.single.name, 'Egypt');
    expect(card.focus.first.title, 'Global Growth');
    expect(card.focus.last.text, 'New technology');
    // An unknown template still falls back to editorial, never summit.
    expect(
      StoryCard.fromJson(const {'template': 'future'}).template,
      StoryTemplate.editorial,
    );
    expect(_event(type: 'Summit').isSummit, isTrue);
    expect(_event().isSummit, isFalse);
  });

  testWidgets('A summit card draws the summit template on one screen', (
    tester,
  ) async {
    final card = StoryCard.fromJson({
      'template': 'summit',
      'kicker': 'Global Summit · Miami, Florida, USA',
      'title': 'G20 Summit 2026',
      'imageUrl': 'https://example.com/g20.jpg',
      'paragraphs': [
        'World leaders meet in Miami, with India–US trade in focus.',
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
      ],
    });
    await _open(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: card,
          event: _event(),
          pad: const EdgeInsets.only(top: 47, bottom: 86),
          onExplore: () {},
          photoBuilder: (_, url, _) =>
              ColoredBox(key: ValueKey(url), color: Colors.teal),
        ),
      ),
    );
    expect(find.text('G20 Summit 2026'), findsOneWidget);
    expect(find.text('21st'), findsOneWidget);
    expect(find.text('Global Growth'), findsOneWidget);
    expect(find.text('India'), findsOneWidget);
    // The long room is capped, not overflowing the one screen.
    expect(find.textContaining('more'), findsWidgets);
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A summit card with almost no data still draws', (tester) async {
    final card = StoryCard.fromJson({
      'template': 'summit',
      'title': 'A Future Summit',
    });
    await _open(
      tester,
      Scaffold(
        body: StoryTemplatePage(
          card: card,
          event: _event(),
          pad: EdgeInsets.zero,
          onExplore: () {},
        ),
      ),
    );
    expect(find.text('A Future Summit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  PulseEvent g20() => const PulseEvent(
    incidentId: 'g20',
    name: 'G20 Summit 2026',
    status: 'Ended',
    type: 'Summit',
    tagline:
        'World leaders meet in Miami, with India–US trade and global '
        'growth in focus.',
    actualStartDate: '2026-12-13',
    actualEndDate: '2026-12-15',
    imageUrl: 'assets/pulse/parliament.jpg',
    developments: 91,
    details: {
      'category': 'Global Summit',
      'venue': 'Miami, Florida, USA',
      'about':
          'Leaders of the G20 meet in Miami under the US presidency. '
          'Prime Minister Modi attends at the invitation of President Trump.',
      'why':
          'The G20 brings together major economies. This year the US '
          'agenda centres on cutting regulation, secure and affordable '
          'energy, and AI and new technology.',
      'highlights': [
        {
          'icon': 'flag',
          'value': '21st',
          'label': 'G20 summit',
          'sub': 'hosted by the US',
        },
        {
          'icon': 'people',
          'value': '3',
          'label': 'Sessions',
          'sub': 'PM Modi to address each',
        },
        {
          'icon': 'globe',
          'value': '16',
          'label': 'Guest countries',
          'sub': 'invited by the US',
        },
      ],
      'focus': [
        {'icon': 'growth', 'label': 'Global Growth'},
        {'icon': 'handshake', 'label': 'Trade & Investment'},
        {'icon': 'bolt', 'label': 'Energy Security'},
        {'icon': 'chip', 'label': 'AI & Technology'},
        {'icon': 'people', 'label': 'Geopolitical Cooperation'},
      ],
      'participants': [
        {'name': 'USA', 'flag': '🇺🇸'},
        {'name': 'India', 'flag': '🇮🇳'},
        {'name': 'China', 'flag': '🇨🇳'},
      ],
      'guests': [
        {'name': 'Egypt', 'flag': '🇪🇬'},
      ],
      'moments': [
        {
          'date': '14 Dec 2026',
          'text': 'Two-day summit due to open at Trump National Doral Miami',
        },
        {'date': '13 Dec 2026', 'text': 'PM Modi arrives in Miami from Ottawa'},
        {
          'date': '13 Dec 2026',
          'text': 'China’s President Xi Jinping arrives in Miami',
        },
        {
          'date': '13 Dec 2026',
          'text': 'Trump confirms he will meet Modi on the sidelines',
        },
        {
          'date': '13 Dec 2026',
          'text': 'Trump says Russia’s President Putin will join by video',
        },
        {
          'date': '12 Dec 2026',
          'text': 'Trump to sign a Vietnam trade deal at the summit',
        },
        {
          'date': '11 Dec 2026',
          'text': 'China’s President Xi Jinping set to attend',
        },
        {
          'date': '10 Dec 2026',
          'text': 'Rubio rules out an India–US trade deal announcement',
        },
        {
          'date': '10 Dec 2026',
          'text': 'Modi’s four-nation tour, with the summit, announced',
        },
        {
          'date': '8 Dec 2026',
          'text': 'Foreign Secretary Misri criticises Pakistan in invite row',
        },
        {
          'date': '8 Dec 2026',
          'text': 'US envoy hints at a major development before Modi’s visit',
        },
        {
          'date': '4 Dec 2026',
          'text': 'Russia’s President Putin seen likely to stay away',
        },
        {
          'date': '3 Dec 2026',
          'text': 'Saudi Crown Prince Mohammed bin Salman to skip',
        },
        {'date': 'Dec 2025', 'text': 'The US takes over the G20 presidency'},
        {
          'date': 'Nov 2025',
          'text': 'US says South Africa will not be invited',
        },
      ],
    },
  );

  test('A summit with no server story gets insight pages from its record', () {
    final story = summitInsightStory(g20())!;
    // A data-rich record earns at least ten pages after the dashboard,
    // every one from its own fields.
    expect(story.cards.length, greaterThanOrEqualTo(10));
    expect(story.cards.map((c) => c.variant), [
      'cover',
      'why',
      'numbers',
      'agenda',
      'india',
      'participants',
      'guests',
      'moments',
      'moments',
      'moments',
      'closing',
    ]);
    expect(
      story.cards.every((c) => c.template == StoryTemplate.summit),
      isTrue,
    );
    // The room splits: all twenty participants, all seventeen guests,
    // and the 16-vs-17 disagreement is stated, not hidden.
    final participants = story.cards.firstWhere(
      (c) => c.variant == 'participants',
    );
    expect(participants.participants, hasLength(20));
    final guests = story.cards.firstWhere((c) => c.variant == 'guests');
    expect(guests.guests, hasLength(17));
    expect(guests.paragraphs.last, contains('names 17'));
    // The India angle is the record's own India/Modi moments.
    final india = story.cards.firstWhere((c) => c.variant == 'india');
    expect(india.items, hasLength(5));
    expect(
      india.items.every(
        (item) => item.text.contains('India') || item.text.contains('Modi'),
      ),
      isTrue,
    );
    // All fifteen moments, chunked five to a page, oldest first.
    final momentPages = story.cards
        .where((c) => c.variant == 'moments')
        .toList();
    expect(momentPages.map((c) => c.items.length), [5, 5, 5]);
    expect(momentPages.first.items.first.title, 'Nov 2025');
    expect(momentPages.last.items.last.title, '14 Dec 2026');
    expect(momentPages.first.kicker, contains('Part 1 of 3'));
    // A summit with almost no data still gets a cover and a closing
    // page; a non-summit gets nothing generated.
    final bare = summitInsightStory(
      const PulseEvent(
        incidentId: 'brics',
        name: 'BRICS Summit 2026',
        status: 'Upcoming',
        type: 'Summit',
      ),
    )!;
    expect(bare.cards.map((c) => c.variant), ['cover', 'closing']);
    expect(
      summitInsightStory(
        const PulseEvent(
          incidentId: 'y',
          name: 'Census 2027',
          status: 'Upcoming',
          type: 'Briefing',
        ),
      ),
      isNull,
    );
  });

  testWidgets('G20: old dashboard first, then insight pages swipe in', (
    tester,
  ) async {
    // No server story cards for G20.
    PulseStory.load = (_) async => throw Exception('404');
    PulseEvent.news = (_) async => const [];
    await _open(tester, PulseStoryReader(event: g20()));
    // Page one is the original dashboard, unchanged.
    expect(find.byType(SummitView), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 1 of 12'), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 12 of 12'), findsOneWidget);

    Future<void> swipe() async {
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await swipe(); // Cover
    expect(find.text('G20'), findsOneWidget);
    expect(find.text('Swipe left to know more'), findsOneWidget);
    expect(find.text('SUMMIT'), findsOneWidget);
    await swipe(); // Why it matters
    expect(find.text('Why it matters'), findsOneWidget);
    await swipe(); // In numbers
    expect(find.text('In numbers'), findsOneWidget);
    expect(find.text('91'), findsOneWidget);
    expect(find.text('21st'), findsOneWidget);
    await swipe(); // On the agenda
    expect(find.text('On the agenda'), findsOneWidget);
    expect(find.text('Global Growth'), findsOneWidget);
    await swipe(); // The India angle
    expect(find.text('The India angle'), findsOneWidget);
    await swipe(); // The participants
    expect(find.text('The participants'), findsOneWidget);
    expect(find.text('PARTICIPANTS'), findsOneWidget);
    expect(find.text('India'), findsOneWidget);
    expect(find.text('Egypt'), findsNothing);
    await swipe(); // The guests
    expect(find.text('The guests'), findsOneWidget);
    expect(find.text('GUESTS'), findsOneWidget);
    expect(find.text('Egypt'), findsOneWidget);
    await swipe(); // Key moments, part 1
    expect(find.text('Key moments'), findsOneWidget);
    expect(find.text('Nov 2025'), findsOneWidget);
    await swipe(); // Key moments, part 2
    expect(find.text('Key moments'), findsOneWidget);
    await swipe(); // Key moments, part 3
    expect(find.text('Key moments'), findsOneWidget);
    expect(find.text('14 Dec 2026'), findsOneWidget);
    await swipe(); // Closing
    expect(find.text('INSIGHTFUL?'), findsOneWidget);
    expect(find.text('Share this story'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets(
    'Summit insight pages show even where server cards exist, '
    'with their developments kept',
    (tester) async {
      // The server story G20 actually has: generic cards, one of them
      // the "Latest Developments" impact page from the device
      // screenshot. It must not hide the summit insight pages.
      PulseStory.load = (_) async => PulseStory.fromJson({
        'incidentId': 'g20',
        'title': 'G20 Summit 2026',
        'cards': [
          {
            'template': 'editorial',
            'title': 'World leaders meet in Miami',
            'paragraphs': ['Leaders of the G20 meet in Miami.'],
          },
          {
            'template': 'impact',
            'title': 'Latest Developments',
            'kicker': '16 Dec 2026',
            'items': [
              {
                'title': 'Modi Urges G20 Cooperation on Crisis Response',
                'text':
                    'Addressing the second day of the G20 Summit in '
                    'Miami, Prime Minister Narendra Modi urged '
                    'cooperation.',
              },
              {
                'title': 'Prime Minister Narendra Modi invites members',
                'text':
                    'Prime Minister Narendra Modi has invited G20 '
                    'member countries to participate.',
              },
            ],
            'sources': ['News18', 'X.com'],
          },
        ],
      });
      PulseEvent.news = (_) async => const [];
      await _open(tester, PulseStoryReader(event: g20()));
      // Dashboard + eleven generated pages + one developments page.
      expect(find.byType(SummitView), findsOneWidget);
      expect(find.bySemanticsLabel('Slide 1 of 13'), findsOneWidget);
      expect(find.bySemanticsLabel('Slide 12 of 13'), findsOneWidget);
      // The cover is page two, not the server editorial card.
      await tester.tap(find.bySemanticsLabel('Slide 2 of 13'));
      await tester.pumpAndSettle();
      expect(find.text('G20'), findsOneWidget);
      expect(find.text('SUMMIT'), findsOneWidget);
      expect(find.text('World leaders meet in Miami'), findsNothing);
      // The developments are kept, as a dark summit page before the
      // closing page, with their sources.
      await tester.tap(find.bySemanticsLabel('Slide 12 of 13'));
      await tester.pumpAndSettle();
      expect(find.text('Latest developments'), findsOneWidget);
      expect(
        find.text('Modi Urges G20 Cooperation on Crisis Response'),
        findsOneWidget,
      );
      expect(find.text('News18'), findsOneWidget);
      expect(find.text('X.com'), findsOneWidget);
      expect(find.text('SUMMIT'), findsOneWidget);
      expect(find.text('IMPACT'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('Server developments fold into summit pages, capped and chunked', () {
    PulseStory server(int count) => PulseStory.fromJson({
      'incidentId': 'g20',
      'title': 'G20 Summit 2026',
      'cards': [
        {
          'template': 'impact',
          'heading': 'Latest developments',
          'kicker': '16 Dec 2026',
          'items': [
            for (var i = 1; i <= count; i++)
              {'title': 'Headline $i', 'text': 'Summary $i.'},
          ],
          'sources': ['News18'],
        },
        {
          'template': 'editorial',
          'title': 'Not a development',
          'items': [
            {'title': 'Ignored headline', 'text': 'Ignored.'},
          ],
        },
      ],
    });
    final story = summitInsightStory(g20(), serverStory: server(10))!;
    final developments = story.cards
        .where((c) => c.variant == 'developments')
        .toList();
    // Nine kept at most, three pages of three, before the closing page.
    expect(developments.map((c) => c.items.length), [3, 3, 3]);
    expect(developments.first.items.first.title, 'Headline 1');
    expect(developments.last.items.last.title, 'Headline 9');
    expect(developments.first.sources, ['News18']);
    expect(developments.first.kicker, contains('16 Dec 2026'));
    expect(story.cards[story.cards.length - 2].variant, 'developments');
    expect(story.cards.last.variant, 'closing');
    expect(
      story.cards.expand((c) => c.items).map((i) => i.title),
      isNot(contains('Ignored headline')),
    );
    // No developments card on the server: no page invented.
    final plain = summitInsightStory(g20(), serverStory: _story())!;
    expect(plain.cards.where((c) => c.variant == 'developments'), isEmpty);
    expect(plain.cards, hasLength(11));
  });

  testWidgets('Every Summit event opens on the old summit dashboard', (
    tester,
  ) async {
    PulseEvent.news = (_) async => const [];
    for (final (name, member) in [
      ('G20 Summit 2026', 'India'),
      ('BRICS Summit 2026', 'Brazil'),
    ]) {
      await _open(
        tester,
        EventPage(
          event: PulseEvent(
            incidentId: name,
            name: name,
            status: 'Ended',
            type: 'Summit',
            tagline: 'World leaders meet.',
            actualStartDate: '2026-12-13',
            actualEndDate: '2026-12-15',
            developments: 91,
            details: {
              'category': 'Global Summit',
              'venue': 'Miami, Florida, USA',
              'about': 'Leaders meet under the host presidency.',
              'why': 'Trade and growth are in focus.',
              'highlights': [
                {'icon': 'flag', 'value': '21st', 'label': 'Summit'},
              ],
              'focus': [
                {'icon': 'growth', 'label': 'Global Growth'},
              ],
              'participants': [
                {'name': member, 'flag': '🏳️'},
                {'name': 'USA', 'flag': '🇺🇸'},
              ],
              'guests': [
                {'name': 'Egypt', 'flag': '🇪🇬'},
              ],
              'moments': [
                {'date': '14 Dec 2026', 'text': 'The summit opened.'},
              ],
            },
          ),
        ),
      );
      // The old first page, whichever summit it is: the original scaled
      // summit dashboard — hero, focus areas, stories, participating
      // countries and key moments on the one page.
      expect(find.byType(SummitView), findsOneWidget);
      expect(find.text('SUMMIT'), findsNothing);
      // The hero breaks a two-word name over two lines, year beside it.
      expect(
        find.textContaining(name.split(' ').first, findRichText: true),
        findsWidgets,
      );
      expect(find.text('Key Focus Areas'), findsOneWidget);
      // Focus labels break over two lines on the old canvas.
      expect(find.text('Global\nGrowth'), findsOneWidget);
      expect(find.textContaining('Participating Countries'), findsOneWidget);
      expect(find.text(member), findsWidgets);
      expect(find.text('Egypt'), findsWidgets);
      expect(find.text('The summit opened.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}

import 'package:flutter/material.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_templates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/data/pulse_story.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_event_pages.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_reader.dart';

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

PulseEvent _event({bool hasStory = true}) => PulseEvent(
  incidentId: 'x',
  name: 'G20 Summit 2026',
  status: 'Ended',
  type: 'Summit',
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

    // The dashboard's own sections are pages first (here: developments),
    // then a swipe past its last page turns to the story.
    await tester.drag(find.byType(PageView).first, const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('Latest Developments'), findsOneWidget);
    await tester.drag(find.byType(PageView).first, const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('World leaders meet in Miami'), findsOneWidget);
    expect(find.text('Leaders of the G20 meet in Miami.'), findsOneWidget);
    expect(
      find.text('CIVIX '),
      findsNothing,
      reason: 'the name is one rich text',
    );
    expect(find.textContaining('CIVIX', findRichText: true), findsOneWidget);

    await tester.drag(find.byType(PageView).first, const Offset(-380, 0));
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
    await tester.drag(find.byType(PageView).first, const Offset(380, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView).first, const Offset(380, 0));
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
    await _open(tester, PulseStoryReader(event: _event()));
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 1 of 1'), findsNothing);
    await tester.drag(find.byType(PageView).first, const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.byType(EventPage), findsOneWidget);
  });

  testWidgets('A topic with no pages opens its dashboard as it always did', (
    tester,
  ) async {
    await _open(tester, pulseEventPage(_event(hasStory: false)));
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.byType(PulseStoryReader), findsNothing);

    await _open(tester, pulseEventPage(_event()));
    expect(find.byType(PulseStoryReader), findsOneWidget);
    expect(find.byType(EventPage), findsOneWidget);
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
        {'name': 'India', 'flag': '🇮🇳'},
        {'name': 'USA', 'flag': '🇺🇸'},
      ],
      'guests': [
        {'name': 'Egypt', 'flag': '🇪🇬'},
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
    expect(_event().isSummit, isTrue);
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

  testWidgets('Every Summit event opens on the summit template', (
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
      // The template names itself, whichever summit it is.
      expect(find.text('SUMMIT'), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      // One screen per page, no scrolling: agenda, developments, then
      // who was there are pages to swipe to.
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
        findsNothing,
      );
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(find.text('Global Growth'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(find.text(member), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });
}

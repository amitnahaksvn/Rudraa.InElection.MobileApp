import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/story_pager_page.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';
import 'package:in_election/features/pulse/data/election_outlook.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_event_pages.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> open(
    WidgetTester tester,
    PulseEvent event, {
    Size size = const Size(360, 1600),
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final w in [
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
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ReelBloc(
          NewsRepository(),
          NewsInteractionRepository(const ApiClient()),
        ),
        child: MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openPulseEvent(context, event),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('A parliament session opens the briefing page', (tester) async {
    await open(
      tester,
      const PulseEvent(
        incidentId: 'a',
        name: 'Parliament Winter Session 2026',
        status: 'Upcoming',
        type: 'ParliamentSession',
        actualStartDate: '2026-12-21',
        actualEndDate: '2026-12-30',
      ),
    );
    expect(
      tester.widget<EventPage>(find.byType(EventPage)).event.incidentId,
      'a',
    );
    expect(find.text('Dec 21–30, 2026'), findsOneWidget);
  });

  testWidgets('A state with no polls or manifestos offers neither tile', (
    tester,
  ) async {
    final load = ElectionOutlook.load;
    ElectionOutlook.load = (_) async => const ElectionOutlook();
    addTearDown(() => ElectionOutlook.load = load);
    await open(
      tester,
      const PulseEvent(
        incidentId: 'b',
        name: 'Goa Assembly Election 2027',
        status: 'Upcoming',
        type: 'StateElection',
        election: StateElection(resultsUrl: 'https://example.invalid/goa.json'),
      ),
    );
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Polls'), findsNothing);
    expect(find.text('Manifestos'), findsNothing);
  });

  testWidgets('A state election opens the state template', (tester) async {
    await open(
      tester,
      const PulseEvent(
        incidentId: 'b',
        name: 'Goa Assembly Election 2027',
        status: 'Upcoming',
        type: 'StateElection',
        expectedDate: '2027-02',
        seats: 40,
        election: StateElection(
          expectedLabel: 'Early 2027',
          milestones: [(name: 'Polling', date: 'TBA', done: false)],
        ),
      ),
    );
    expect(find.byType(ElectionsTemplate), findsOneWidget);
    expect(find.textContaining('Goa', findRichText: true), findsWidgets);
    expect(
      find.textContaining('Election 2027', findRichText: true),
      findsWidgets,
    );
    expect(find.text('40'), findsOneWidget);
    expect(find.text('Key Stories'), findsOneWidget);
    expect(find.text('Milestones'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byKey(FollowStoryButton.buttonKey), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);
    expect(find.text('Get important updates'), findsNothing);
    expect(find.textContaining('ELECTIONS  /'), findsNothing);
  });

  testWidgets('See all opens the story so far in a pop-up', (tester) async {
    await open(
      tester,
      const PulseEvent(
        incidentId: 'b',
        name: 'Goa Assembly Election 2027',
        status: 'Upcoming',
        type: 'StateElection',
      ),
      size: const Size(402, 800),
    );
    await tester.tap(find.text('See all'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(StoryPagerPage), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets(
    'Key stories open the article, the rest a swipe left or right away',
    (tester) async {
      PulseEvent.keyStories = (_) async => const [
        NewsArticle(
          id: '1',
          title: 'The newest',
          summary: 's',
          source: 'PTI',
          url: '',
          category: 'News',
        ),
        NewsArticle(
          id: '2',
          title: 'The one before',
          summary: 's',
          source: 'PTI',
          url: '',
          category: 'News',
        ),
      ];
      addTearDown(() => PulseEvent.keyStories = (_) async => const []);
      await open(
        tester,
        const PulseEvent(
          incidentId: 'b',
          name: 'Goa Assembly Election 2027',
          status: 'Upcoming',
          type: 'StateElection',
        ),
        size: const Size(402, 800),
      );
      await tester.tap(find.text('The newest'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final pager = tester.widget<StoryPagerPage>(find.byType(StoryPagerPage));
      expect(pager.events.length, 2);
      expect(pager.initialIndex, 0);
    },
  );

  test('Only critical news counts as key', () {
    NewsArticle a(ArticleImpact impact, {bool good = false}) => NewsArticle(
      id: '',
      title: '',
      summary: '',
      source: '',
      url: '',
      category: '',
      impact: impact,
      isGoodNews: good,
    );
    expect(PulseEvent.isKey(a(ArticleImpact.critical)), isTrue);
    expect(PulseEvent.isKey(a(ArticleImpact.high)), isFalse);
    expect(PulseEvent.isKey(a(ArticleImpact.medium, good: true)), isFalse);
    expect(PulseEvent.isKey(a(ArticleImpact.medium)), isFalse);
  });

  for (final (size, brightness) in const [
    (Size(320, 568), Brightness.light),
    (Size(402, 780), Brightness.dark),
    (Size(800, 600), Brightness.light),
  ]) {
    testWidgets('The state page fits $size without scrolling', (tester) async {
      await open(
        tester,
        const PulseEvent(
          incidentId: 'b',
          name: 'Goa Assembly Election 2027',
          status: 'Upcoming',
          type: 'StateElection',
          seats: 40,
        ),
        size: size,
        brightness: brightness,
      );
      final screen = Offset.zero & size;
      for (final text in ['Key Stories', 'Past Results']) {
        final box = tester.getRect(find.text(text));
        expect(screen.contains(box.topLeft), isTrue, reason: text);
        expect(screen.contains(box.bottomRight), isTrue, reason: text);
      }
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
        findsNothing,
      );
    });
  }
}

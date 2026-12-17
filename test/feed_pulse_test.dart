import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/pulse/data/feed_pulse_plan.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/feed_pulse_page.dart';
import 'package:in_election/core/widgets/app_back_button.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_top_bar.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

model.NewsArticle _story(int i) => model.NewsArticle(
  id: 'story-$i',
  title: 'Story number $i',
  summary: 'Summary of story $i.',
  source: 'Example source',
  url: 'https://example.com/$i',
  imageUrl: 'https://example.com/$i.jpg',
  category: 'News',
  newsFeed: true,
);

class _Feed extends NewsRepository {
  _Feed() : super(client: const ApiClient());
  @override
  Future<model.NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async =>
      model.NewsFeedPage(items: [for (var i = 0; i < 30; i++) _story(i)]);
}

class _Interactions extends NewsInteractionRepository {
  _Interactions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => InteractionState();
}

PulseEvent _topic(String name, String status, [String? date]) => PulseEvent(
  incidentId: name,
  name: name,
  status: status,
  expectedDate: date,
);

void main() {
  test('one card after 7 stories, then 5 to 8 apart', () {
    for (var seed = 0; seed < 200; seed++) {
      final slots = FeedPulsePlan.slots(7, Random(seed));
      expect(slots.first, 6);
      for (var i = 1; i < slots.length; i++) {
        expect(slots[i] - slots[i - 1], inInclusiveRange(5, 8));
      }
    }
  });

  test('a reader part way down gets cards only ahead, and ads keep theirs', () {
    final ahead = FeedPulsePlan.slots(3, Random(1), from: 20);
    expect(ahead.first, greaterThanOrEqualTo(25));
    final moved = FeedPulsePlan.slots(
      3,
      Random(1),
      taken: (story) => (story + 1) % 7 == 0,
    );
    expect(moved.first, 7);
    expect(moved.every((story) => (story + 1) % 7 != 0), isTrue);
  });

  test('topics under way come first, then the soonest; ended ones not', () {
    final picked = FeedPulsePlan.pick([
      _topic('Summit', 'Ended'),
      _topic('Election', 'Upcoming', '2027-02'),
      _topic('Census', 'Ongoing'),
      _topic('Session', 'Upcoming', '2026-12-21'),
    ]);
    expect(picked.map((e) => e.name), ['Census', 'Session', 'Election']);
  });

  testWidgets('For You shows one topic after the seventh story', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await OnboardingStorage.init();
    final before = PulseEvent.load;
    final news = PulseEvent.news;
    addTearDown(() {
      PulseEvent.load = before;
      PulseEvent.news = news;
    });
    PulseEvent.news = (_) async => const [];
    PulseEvent.load = () async => [
      _topic('Census', 'Ongoing'),
      _topic('Kumbh Mela', 'Ongoing'),
    ];
    final bloc = ReelBloc(_Feed(), _Interactions());
    addTearDown(bloc.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const NewsFeedPage(),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final pager = tester.widget<PageView>(find.byType(PageView)).controller!;
    Future<void> goTo(int page) async {
      pager.jumpToPage(page);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    final tabs = find.byType(ReelTopBar).hitTestable();
    final built = find.byType(FeedPulsePage, skipOffstage: false);
    // Three swipes short, nothing of the topic yet; two short, its screen is
    // already built off the screen, to load ahead.
    await goTo(4);
    expect(built, findsNothing);
    await goTo(5);
    expect(built, findsOneWidget);
    expect(find.byType(FeedPulsePage), findsNothing);
    await goTo(6);
    expect(find.byType(FeedPulsePage), findsNothing);
    expect(tabs, findsOneWidget);
    await goTo(7);
    expect(find.byType(FeedPulsePage), findsOneWidget);
    // The topic's own screen, with nothing in it to go back with.
    expect(find.byType(EventPage), findsOneWidget);
    expect(find.textContaining('Census', findRichText: true), findsWidgets);
    expect(find.byType(AppBackButton), findsNothing);
    // The topic has the whole screen; the next story brings the tabs back.
    expect(tabs, findsNothing);
    expect(tester.takeException(), isNull);
    await goTo(8);
    expect(find.byType(FeedPulsePage), findsNothing);
    expect(find.text('Story number 7'), findsOneWidget);
    expect(tabs, findsOneWidget);
  });

  testWidgets('a drag past the end of a list turns the page, once', (
    tester,
  ) async {
    final turns = <int>[];
    final before = PulseEvent.news;
    addTearDown(() => PulseEvent.news = before);
    PulseEvent.news = (_) async => const [];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: FeedPulsePage(
          event: _topic('Census', 'Ongoing'),
          onPast: turns.add,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final context = tester.element(find.byType(EventPage));
    ScrollStartNotification(
      metrics: _metrics,
      context: context,
    ).dispatch(context);
    for (var i = 0; i < 4; i++) {
      OverscrollNotification(
        metrics: _metrics,
        context: context,
        overscroll: 20,
        dragDetails: DragUpdateDetails(globalPosition: Offset.zero),
      ).dispatch(context);
    }
    expect(turns, [1]);
  });
}

final _metrics = FixedScrollMetrics(
  minScrollExtent: 0,
  maxScrollExtent: 100,
  pixels: 100,
  viewportDimension: 200,
  axisDirection: AxisDirection.down,
  devicePixelRatio: 1,
);

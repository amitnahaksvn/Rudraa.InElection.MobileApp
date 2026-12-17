import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart'
    as page;
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_state.dart';

NewsArticle _story(String tab, int i) => NewsArticle(
  id: '$tab-$i',
  title: '${tab.toUpperCase()} story $i',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/$tab/$i',
  category: 'News',
  newsFeed: true,
  // One story each: the feed collapses articles of the same incident.
  incidentId: '$tab-incident-$i',
  impact: ArticleImpact.high,
);

/// Ten stories per tab, and a record of every page asked for.
class _Feed extends NewsRepository {
  final asked = <FeedTab>[];
  _Feed() : super(client: const ApiClient());

  int askedFor(FeedTab tab) => asked.where((t) => t == tab).length;

  @override
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async {
    asked.add(tab);
    return NewsFeedPage(
      items: [for (var i = 0; i < 10; i++) _story(tab.name, i)],
    );
  }
}

class _Interactions extends NewsInteractionRepository {
  _Interactions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => InteractionState();
  @override
  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async =>
      {};
}

Future<void> _settled(ReelBloc bloc) => bloc.stream.firstWhere(
  (ReelState s) => !s.loading && !s.refreshing && s.cards.isNotEmpty,
);

Future<void> _switchTo(ReelBloc bloc, FeedTab tab) async {
  bloc.add(ReelFeedTabChanged(tab));
  await Future<void>.delayed(Duration.zero);
  if (bloc.state.loading || bloc.state.refreshing) await _settled(bloc);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    StoryFollows.follows.value = {};
  });

  test(
    'The tabs are For You, Around You, Following, Top Stories, Good News, Vitals and Watch Next',
    () async {
      final paths = <String>[];
      final client = _PathClient(paths);
      await NewsRepository(client: client).getFeed(tab: FeedTab.top);
      expect(paths, ['/api/NewsFeed?limit=25&tab=top']);
      expect(FeedTab.values.map((t) => t.label), [
        'For You',
        'Around You',
        'Following',
        'Top Stories',
        'Good News',
        'Vitals',
        'Watch Next',
      ]);
    },
  );

  test(
    'The other tabs are fetched ahead, so opening one is not a spinner',
    () async {
      final feed = _Feed();
      final bloc = ReelBloc(feed, _Interactions());
      addTearDown(bloc.close);
      await _settled(bloc);
      await pumpEventQueue();
      expect(bloc.readyFirstStory(FeedTab.top)?.id, 'top-0');
      expect(bloc.readyFirstStory(FeedTab.goodNews)?.id, 'goodNews-0');
      final topFetches = feed.askedFor(FeedTab.top);

      await _switchTo(bloc, FeedTab.top);
      expect(bloc.state.loading, isFalse);
      expect(bloc.state.cards.first.id, 'top-0');
      expect(feed.askedFor(FeedTab.top), topFetches);
    },
  );

  test('Vitals and Watch Next ask the API for nothing', () async {
    final feed = _Feed();
    final bloc = ReelBloc(feed, _Interactions());
    await _settled(bloc);
    // The other tabs are fetched ahead in the background; let that finish.
    await pumpEventQueue();
    final asked = feed.asked.length;

    await _switchTo(bloc, FeedTab.vitals);
    bloc.add(const ReelHomeReselected());
    await pumpEventQueue();
    expect(bloc.state.feedTab, FeedTab.vitals);
    expect(bloc.state.refreshing, isFalse);
    expect(feed.asked.length, asked);

    await _switchTo(bloc, FeedTab.watchNext);
    bloc.add(const ReelHomeReselected());
    await pumpEventQueue();
    expect(bloc.state.feedTab, FeedTab.watchNext);
    expect(feed.asked.length, asked);

    await _switchTo(bloc, FeedTab.forYou);
    expect(bloc.state.cards, isNotEmpty);
    await bloc.close();
  });

  test(
    'Coming back to a tab shows it where the reader left it, without a fetch',
    () async {
      final feed = _Feed();
      final bloc = ReelBloc(feed, _Interactions());
      addTearDown(bloc.close);
      await _settled(bloc);
      bloc.add(const ReelPageChanged(5));
      await Future<void>.delayed(Duration.zero);
      final forYou = bloc.state.cards;
      final forYouFetches = feed.askedFor(FeedTab.forYou);

      await _switchTo(bloc, FeedTab.goodNews);
      expect(bloc.state.feedTab, FeedTab.goodNews);
      expect(bloc.state.activeIndex, 0);
      expect(bloc.state.cards.first.id, 'goodNews-0');

      await _switchTo(bloc, FeedTab.forYou);
      expect(bloc.state.feedTab, FeedTab.forYou);
      expect(bloc.state.activeIndex, 5);
      expect(bloc.state.cards, forYou);
      expect(bloc.state.loading, isFalse);
      expect(feed.askedFor(FeedTab.forYou), forYouFetches);

      // And Good News, left at its first story, is kept too.
      final goodNewsFetches = feed.askedFor(FeedTab.goodNews);
      await _switchTo(bloc, FeedTab.goodNews);
      expect(bloc.state.cards.first.id, 'goodNews-0');
      expect(feed.askedFor(FeedTab.goodNews), goodNewsFetches);
    },
  );

  test('Choosing the tab already on screen still reloads it', () async {
    final feed = _Feed();
    final bloc = ReelBloc(feed, _Interactions());
    addTearDown(bloc.close);
    await _settled(bloc);
    final before = feed.askedFor(FeedTab.forYou);
    bloc.add(const ReelFeedTabChanged(FeedTab.forYou));
    await bloc.stream.firstWhere((s) => s.refreshing);
    await bloc.stream.firstWhere((s) => !s.refreshing);
    expect(feed.askedFor(FeedTab.forYou), greaterThan(before));
  });

  test(
    'Following, changed while the reader is on another tab, reloads on return',
    () async {
      final feed = _Feed();
      final bloc = ReelBloc(feed, _Interactions());
      addTearDown(bloc.close);
      await _settled(bloc);
      // Something followed, so Following asks the API.
      StoryFollows.follows.value = {
        'a': FollowedStory(
          incidentId: 'a',
          name: 'A',
          followedAt: DateTime(2026),
        ),
      };
      await _switchTo(bloc, FeedTab.following);
      await _switchTo(bloc, FeedTab.forYou);
      final fetches = feed.askedFor(FeedTab.following);

      StoryFollows.follows.value = {
        ...StoryFollows.follows.value,
        'b': FollowedStory(
          incidentId: 'b',
          name: 'B',
          followedAt: DateTime(2026),
        ),
      };
      await _switchTo(bloc, FeedTab.following);
      expect(feed.askedFor(FeedTab.following), fetches + 1);
    },
  );

  test('Left tabs load afresh once they have expired', () async {
    final feed = _Feed();
    final bloc = ReelBloc(feed, _Interactions());
    addTearDown(bloc.close);
    await _settled(bloc);
    await _switchTo(bloc, FeedTab.top);
    bloc.add(const ReelLeftTabsExpired());
    final fetches = feed.askedFor(FeedTab.forYou);
    await _switchTo(bloc, FeedTab.forYou);
    expect(feed.askedFor(FeedTab.forYou), fetches + 1);
    expect(bloc.state.activeIndex, 0);
  });

  testWidgets('The feed comes back on screen at the story the reader left', (
    tester,
  ) async {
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
          home: const page.NewsFeedPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(PageView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(bloc.state.activeIndex, 3);

    // Through the bloc, as the tab does: a tap's ink sparkle needs a shader
    // the test host may not be able to load.
    expect(find.text('Top Stories'), findsOneWidget);
    expect(find.text('Trending'), findsNothing);
    bloc.add(const ReelFeedTabChanged(FeedTab.top));
    await tester.pumpAndSettle();
    expect(find.text('TOP story 0'), findsOneWidget);

    bloc.add(const ReelFeedTabChanged(FeedTab.forYou));
    await tester.pumpAndSettle();
    expect(bloc.state.activeIndex, 3);
    expect(find.text('FORYOU story 3'), findsOneWidget);
    expect(find.text('FORYOU story 0'), findsNothing);
  });
}

class _PathClient extends ApiClient {
  final List<String> paths;
  _PathClient(this.paths) : super();
  @override
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) => get(path);
  @override
  Future<dynamic> get(String path) async {
    paths.add(path);
    return {'items': <dynamic>[]};
  }
}

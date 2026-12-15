import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/presentation/deep_link_listener.dart';
import 'package:in_election/features/news/presentation/pages/article_page.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/pages/saved_articles_page.dart';
import 'package:in_election/features/news/presentation/pages/story_pager_page.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';
import 'package:in_election/features/parties/domain/entities/party_detail.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';

model.NewsArticle article(
  String id, {
  model.ArticleImpact impact = model.ArticleImpact.high,
  List<model.NewsArticleSource> sources = const [],
}) => model.NewsArticle(
  id: id,
  title: 'Report $id',
  summary: 'The recorded development.',
  source: 'Example source',
  url: 'https://example.com/$id',
  category: 'General',
  newsFeed: true,
  incidentId: 'story',
  impact: impact,
  sources: sources,
);

class ReleaseFeed extends NewsRepository {
  /// Reads of the For You feed, the one these tests are about.
  int calls = 0;

  /// Reads of the other tabs, which the bloc fetches ahead of their being opened.
  int warmCalls = 0;
  int articleCalls = 0;
  final bool lowFirst;

  /// Articles that can't be had, as a withdrawn story can't.
  final Set<String> missing;
  ReleaseFeed({this.lowFirst = false, this.missing = const {}});
  @override
  Future<model.NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async {
    if (tab != FeedTab.forYou) {
      warmCalls++;
    } else {
      calls++;
    }
    if (lowFirst && before == null) {
      return model.NewsFeedPage(
        items: [article('low', impact: model.ArticleImpact.low)],
        nextCursor: 'next',
      );
    }
    return model.NewsFeedPage(
      items: [
        article('high'),
        article('medium', impact: model.ArticleImpact.medium),
      ],
    );
  }

  @override
  Future<model.StoryTimeline> getTimeline(
    String incidentId, {
    String? before,
  }) async => model.StoryTimeline(
    description: 'All developments',
    items: [
      article(
        'low',
        impact: model.ArticleImpact.low,
        sources: const [
          model.NewsArticleSource(
            id: 'report',
            name: 'Named publisher',
            url: 'https://example.com/report',
          ),
        ],
      ),
    ],
  );
  @override
  Future<model.NewsArticle> getArticle(String articleId) async {
    articleCalls++;
    if (missing.contains(articleId)) throw const ApiException(404, '');
    return article(articleId);
  }
}

class ReleaseInteractions extends NewsInteractionRepository {
  final bool expire;
  int calls = 0;
  ReleaseInteractions({this.expire = false}) : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => const InteractionState();
  Future<List<model.NewsArticle>> list() async {
    calls++;
    if (expire && TokenStorage.token != 'renewed') {
      throw const ApiException(401, '');
    }
    return [article('kept')];
  }

  @override
  Future<List<model.NewsArticle>> getSaved() => list();
  @override
  Future<List<model.NewsArticle>> getLiked() => list();
  @override
  Future<List<model.NewsArticle>> getDisliked() => list();
}

Widget app(
  ReelBloc bloc,
  Widget page, {
  GlobalKey<NavigatorState>? navigatorKey,
}) => BlocProvider.value(
  value: bloc,
  child: MaterialApp(
    navigatorKey: navigatorKey,
    theme: AppTheme.light(),
    home: page,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
  ),
);

/// Answers the app_links plugin, which has no platform side in a widget test.
void mockAppLinks(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  const methods = MethodChannel('com.llfbandit.app_links/messages');
  const events = EventChannel('com.llfbandit.app_links/events');
  messenger.setMockMethodCallHandler(methods, (_) async => null);
  messenger.setMockStreamHandler(
    events,
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockStreamHandler(events, null);
  });
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // A returning reader: the first-launch swipe hint has been seen, and its
    // looping animation would keep pumpAndSettle from ever settling.
    SharedPreferences.setMockInitialValues({'hint_seen_swipe_feed': true});
    await TokenStorage.init();
    await ThemeStorage.init();
  });

  test(
    'A low-only first page follows its cursor; low events remain in the chronology',
    () async {
      final repo = ReleaseFeed(lowFirst: true);
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      final loaded = await bloc.stream.firstWhere(
        (s) => !s.loading && !s.refreshing,
      );
      expect(loaded.cards.map((c) => c.id), ['high', 'medium']);
      expect(repo.calls, 2);
      expect(
        (await repo.getTimeline('story')).items.single.impact,
        model.ArticleImpact.low,
      );
    },
  );

  testWidgets(
    'Pull down refreshes from the top; a later page does not refresh',
    (tester) async {
      final repo = ReleaseFeed();
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      await tester.pumpWidget(app(bloc, const NewsFeedPage()));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(bloc.state.activeIndex, 1);
      expect(repo.calls, 1);
      await tester.drag(find.byType(PageView), const Offset(0, 700));
      await tester.pumpAndSettle();
      expect(repo.calls, 1);
      await tester.drag(find.byType(PageView), const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
      expect(bloc.state.activeIndex, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Long standby returns from another route to a refreshed main feed; short standby preserves it',
    (tester) async {
      final repo = ReleaseFeed();
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      var now = DateTime.utc(2026, 9, 25);
      await tester.pumpWidget(app(bloc, NewsFeedPage(now: () => now)));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(NewsFeedPage));
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other page')),
        ),
      );
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Other page'), findsOneWidget);
      expect(repo.calls, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 31));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Other page'), findsNothing);
      expect(repo.calls, 2);
      expect(bloc.state.activeNavTab, 0);
    },
  );

  List<String> cardIds(ReelBloc bloc) =>
      bloc.state.cards.map((c) => c.id).toList();

  testWidgets(
    'A tapped alert that ends a long standby is the first story of a fresh feed',
    (tester) async {
      mockAppLinks(tester);
      final repo = ReleaseFeed();
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      final navigatorKey = GlobalKey<NavigatorState>();
      var now = DateTime.utc(2026, 9, 25);
      await tester.pumpWidget(
        app(
          bloc,
          DeepLinkListener(
            navigatorKey: navigatorKey,
            child: NewsFeedPage(now: () => now),
          ),
          navigatorKey: navigatorKey,
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, 1);

      // Android delivers the tap just before it reports the app resumed.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 31));
      PushNotifications.debugTap(
        Uri.parse('civix://article/65f0c0ffee0000000000a1e7'),
      );
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(ArticlePage), findsNothing);
      expect(cardIds(bloc), ['65f0c0ffee0000000000a1e7', 'high', 'medium']);
      expect(find.text('Report 65f0c0ffee0000000000a1e7'), findsOneWidget);
      // The open loaded the feed; the resume did not load it again over it.
      expect(repo.calls, 2);

      // The next story is a swipe away, as anywhere in the feed.
      await tester.drag(find.byType(PageView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(bloc.state.activeIndex, 1);
      expect(find.text('Report high'), findsOneWidget);

      // A long standby with no tap reloads the feed, and the story has had
      // its turn.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 31));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(repo.calls, 3);
      expect(cardIds(bloc), ['high', 'medium']);
    },
  );

  testWidgets(
    'a tapped alert brings the reader back to For You from any page and tab',
    (tester) async {
      mockAppLinks(tester);
      final repo = ReleaseFeed();
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        app(
          bloc,
          DeepLinkListener(
            navigatorKey: navigatorKey,
            child: NewsFeedPage(now: () => DateTime.utc(2026, 9, 25)),
          ),
          navigatorKey: navigatorKey,
        ),
      );
      await tester.pumpAndSettle();
      bloc.add(const ReelFeedTabChanged(FeedTab.goodNews));
      await tester.pumpAndSettle();
      // The reader is somewhere other than Home when the alerts come.
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Where I was')),
        ),
      );
      await tester.pumpAndSettle();

      for (final id in [
        '65f0c0ffee0000000000a1e7',
        '65f0c0ffee0000000000a1e8',
        '65f0c0ffee0000000000a1e9',
      ]) {
        PushNotifications.debugTap(Uri.parse('civix://article/$id'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Where I was'), findsNothing);
      expect(bloc.state.feedTab, FeedTab.forYou);
      // The last one tapped leads; the ones before it are not stacked up.
      expect(cardIds(bloc), ['65f0c0ffee0000000000a1e9', 'high', 'medium']);
      expect(bloc.state.activeIndex, 0);

      // The same alert again, while its story is on screen, changes nothing.
      final articleCalls = repo.articleCalls;
      final feedCalls = repo.calls;
      PushNotifications.debugTap(
        Uri.parse('civix://article/65f0c0ffee0000000000a1e9'),
      );
      await tester.pumpAndSettle();
      expect(repo.articleCalls, articleCalls);
      expect(repo.calls, feedCalls);

      // The tab the reader left is kept as they left it.
      bloc.add(const ReelFeedTabChanged(FeedTab.goodNews));
      await tester.pumpAndSettle();
      expect(repo.calls, feedCalls);
      // And For You, gone back to, still leads with the story.
      bloc.add(const ReelFeedTabChanged(FeedTab.forYou));
      await tester.pumpAndSettle();
      expect(cardIds(bloc).first, '65f0c0ffee0000000000a1e9');

      // Home means the latest news: the story has had its turn.
      bloc.add(const ReelHomeReselected());
      await tester.pumpAndSettle();
      expect(cardIds(bloc), ['high', 'medium']);
    },
  );

  testWidgets('an alert for a story that is gone still opens the feed', (
    tester,
  ) async {
    mockAppLinks(tester);
    final repo = ReleaseFeed(missing: {'65f0c0ffee0000000000a1e7'});
    final bloc = ReelBloc(repo, ReleaseInteractions());
    addTearDown(bloc.close);
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      app(
        bloc,
        DeepLinkListener(
          navigatorKey: navigatorKey,
          child: NewsFeedPage(now: () => DateTime.utc(2026, 9, 25)),
        ),
        navigatorKey: navigatorKey,
      ),
    );
    await tester.pumpAndSettle();

    PushNotifications.debugTap(
      Uri.parse('civix://article/65f0c0ffee0000000000a1e7'),
    );
    await tester.pumpAndSettle();
    expect(cardIds(bloc), ['high', 'medium']);
    expect(find.text('That story isn’t available any more.'), findsOneWidget);
  });

  for (final kind in ArticleListKind.values) {
    testWidgets(
      '${kind.name} list recovers from 401 by signing in and reloads the original list',
      (tester) async {
        await TokenStorage.save('expired');
        final repo = ReleaseInteractions(expire: true);
        final bloc = ReelBloc(ReleaseFeed(), repo);
        addTearDown(bloc.close);
        await tester.pumpWidget(
          app(
            bloc,
            SavedArticlesPage(
              kind: kind,
              repository: repo,
              signInBuilder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    await TokenStorage.save('renewed');
                    if (context.mounted) Navigator.pop(context, true);
                  },
                  child: const Text('Complete sign in'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sign in'), findsOneWidget);
        expect(find.text('Retry'), findsNothing);
        await tester.tap(find.text('Sign in'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Complete sign in'));
        await tester.pumpAndSettle();
        expect(repo.calls, 2);
        expect(find.text('Report kept'), findsOneWidget);
        expect(find.text("Couldn't load your list"), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Priority colours the bubble, not the text, and a development opens the story',
    (tester) async {
      final repo = ReleaseFeed();
      final bloc = ReelBloc(repo, ReleaseInteractions());
      addTearDown(bloc.close);
      await tester.pumpWidget(
        app(
          bloc,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showStoryTimeline(
                  context,
                  article('high'),
                  repository: repo,
                ),
                child: const Text('Timeline'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      // Priority is carried by the bubble's colour, never by a text suffix.
      expect(find.textContaining('priority'), findsNothing);
      final bubbleColors = tester
          .widgetList<Container>(find.byKey(const ValueKey('priorityBubble')))
          .map((c) => (c.decoration! as BoxDecoration).border!.top.color)
          .toSet();
      final context = tester.element(find.text('Timeline'));
      expect(
        bubbleColors,
        contains(priorityColor(context, model.ArticleImpact.low)),
      );

      // A development names no outlet on the rail; the story it opens does.
      expect(find.byTooltip('Named publisher'), findsNothing);
      await tester.tap(find.text('Report low'));
      await tester.pumpAndSettle();
      final pager = tester.widget<StoryPagerPage>(find.byType(StoryPagerPage));
      expect(pager.events[pager.initialIndex].id, 'low');
      expect(find.text('Report low'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Leader relevance prioritises current senior roles, not alphabetic names',
    () {
      PartyLeader leader(
        int id,
        String name,
        String role,
        bool current,
        int year,
      ) => PartyLeader(
        personId: id,
        fullName: name,
        role: role,
        tenure: '',
        isCurrent: current,
        displayOrder: 0,
        startYear: year,
      );
      final leaders = [
        leader(1, 'Aaron', 'Founder', false, 1980),
        leader(2, 'Zoya', 'President', true, 2022),
        leader(3, 'Bina', 'NotableLeader', true, 2025),
        leader(4, 'Yash', 'NotableLeader', true, 2026),
      ]..sort(comparePartyLeaders);
      expect(leaders.map((l) => l.personId), [2, 4, 3, 1]);
    },
  );
}

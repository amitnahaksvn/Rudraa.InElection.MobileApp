import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/analytics/analytics.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_state.dart';

class _Recorder implements AnalyticsSink {
  final events = <(String, Map<String, Object>)>[];
  final screens = <String>[];
  final properties = <String, String?>{};

  List<String> get names => [for (final e in events) e.$1];
  List<Object?> idsOf(String name) => [
    for (final e in events)
      if (e.$1 == name) e.$2['article_id'],
  ];

  @override
  Future<void> log(String name, Map<String, Object> params) async =>
      events.add((name, params));
  @override
  Future<void> screen(String name) async => screens.add(name);
  @override
  Future<void> userProperty(String name, String? value) async =>
      properties[name] = value;
}

NewsArticle _story(String tab, int i) => NewsArticle(
  id: '$tab-$i',
  title: '${tab.toUpperCase()} story $i',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/$tab/$i',
  category: 'Politics',
  newsFeed: true,
  incidentId: '$tab-incident-$i',
  impact: ArticleImpact.high,
);

class _Feed extends NewsRepository {
  _Feed() : super(client: const ApiClient());
  @override
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async =>
      NewsFeedPage(items: [for (var i = 0; i < 10; i++) _story(tab.name, i)]);
}

class _Interactions extends NewsInteractionRepository {
  _Interactions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => InteractionState();
  @override
  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async =>
      {};
  @override
  Future<void> setLiked(NewsArticle article, bool liked) async {}
  @override
  Future<void> setSaved(NewsArticle article, bool saved) async {}
}

Future<void> _settled(ReelBloc bloc) => bloc.stream.firstWhere(
  (ReelState s) => !s.loading && !s.refreshing && s.cards.isNotEmpty,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Recorder sink;

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    StoryFollows.follows.value = {};
    Analytics.debugReset();
    sink = _Recorder();
    Analytics.debugSink = sink;
  });
  tearDown(Analytics.debugReset);

  test(
    'The first story and every story swiped to count as one view each',
    () async {
      final bloc = ReelBloc(_Feed(), _Interactions());
      addTearDown(bloc.close);
      await _settled(bloc);
      await pumpEventQueue();
      expect(sink.idsOf('story_view'), ['forYou-0']);
      final first = sink.events.firstWhere((e) => e.$1 == 'story_view').$2;
      expect(first, {
        'article_id': 'forYou-0',
        'feed_tab': 'forYou',
        'position': 0,
        'category': 'Politics',
        'impact': 'high',
      });

      bloc.add(const ReelPageChanged(1));
      bloc.add(const ReelPageChanged(2));
      // Settling on the same story again (a rebuild) is not another view.
      bloc.add(const ReelPageChanged(2));
      // Back up to the first is a fresh look at it.
      bloc.add(const ReelPageChanged(0));
      await pumpEventQueue();
      expect(sink.idsOf('story_view'), [
        'forYou-0',
        'forYou-1',
        'forYou-2',
        'forYou-0',
      ]);
    },
  );

  test(
    'Switching feed tab reports the screen and the story it opens on',
    () async {
      final bloc = ReelBloc(_Feed(), _Interactions());
      addTearDown(bloc.close);
      await _settled(bloc);
      await pumpEventQueue();
      Analytics.bottomTab(0);

      bloc.add(const ReelFeedTabChanged(FeedTab.top));
      await pumpEventQueue();
      if (bloc.state.loading) await _settled(bloc);
      await pumpEventQueue();
      expect(sink.screens, ['feed_forYou', 'feed_top']);
      expect(sink.idsOf('story_view').last, 'top-0');

      // Vitals has no stories, but is still a screen.
      bloc.add(const ReelFeedTabChanged(FeedTab.vitals));
      await pumpEventQueue();
      expect(sink.screens.last, 'feed_vitals');
    },
  );

  test('Bottom-menu tabs are screens; Home is the feed tab it shows', () {
    Analytics.bottomTab(0);
    Analytics.bottomTab(3);
    Analytics.feedTab('goodNews'); // not on Home: no screen
    Analytics.bottomTab(4);
    Analytics.bottomTab(4); // same screen twice is one
    Analytics.bottomTab(0);
    expect(sink.screens, ['feed_forYou', 'pulse', 'you', 'feed_goodNews']);
  });

  test('A guest tapping like is not counted: nothing was liked', () async {
    final bloc = ReelBloc(_Feed(), _Interactions());
    addTearDown(bloc.close);
    await _settled(bloc);
    bloc.add(ReelLikeToggled(_story('forYou', 0)));
    await pumpEventQueue();
    expect(sink.names, isNot(contains('like')));
  });

  test('Likes and saves of a signed-in reader count, take-backs too', () async {
    await TokenStorage.save('token', phoneNumber: '+911234567890');
    final bloc = ReelBloc(_Feed(), _Interactions());
    addTearDown(bloc.close);
    await _settled(bloc);
    await pumpEventQueue();
    final article = _story('forYou', 0);

    bloc.add(ReelLikeToggled(article));
    await pumpEventQueue();
    bloc.add(ReelLikeToggled(article));
    await pumpEventQueue();
    bloc.add(ReelSaveToggled(article));
    await pumpEventQueue();
    expect(sink.names.where((n) => n != 'story_view'), [
      'like',
      'unlike',
      'save',
    ]);
  });

  test('With no sink (Firebase never started) nothing throws', () {
    Analytics.debugReset();
    Analytics.share('x');
    Analytics.sourceOpen('The Hindu');
    Analytics.notificationOpen('civix://a/1');
    Analytics.pulseView('i', from: 'feed');
  });
}

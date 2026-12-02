import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/saved_articles_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';

const _story = NewsArticle(
  id: 'disliked-one',
  title: 'A story the reader disliked',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/one',
  imageUrl: 'https://example.com/one.jpg',
  category: 'News',
  newsFeed: true,
);

class _Feed extends NewsRepository {
  _Feed() : super(client: const ApiClient());
  @override
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async => const NewsFeedPage(items: []);
}

class _Disliked extends NewsInteractionRepository {
  _Disliked() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async =>
      InteractionState(disliked: {_story.id});
  @override
  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async =>
      {};
  @override
  Future<List<NewsArticle>> getDisliked() async => [_story];
}

/// Records what the repository sends.
class _RecordingClient extends ApiClient {
  final posts = <(String, Map<String, dynamic>)>[];
  final deletes = <String>[];
  _RecordingClient() : super();
  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    posts.add((path, body));
    return true;
  }

  @override
  Future<dynamic> delete(String path) async {
    deletes.add(path);
    return true;
  }
}

Widget _view(NewsArticle article) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  ),
  home: Scaffold(
    body: ImmersiveArticleView(
      article: article,
      colors: AppColorScheme.dark,
      isLiked: false,
      isSaved: false,
      onLike: () {},
      onSave: () {},
    ),
  ),
);

void _noop() {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await TokenStorage.save('token', phoneNumber: '+911234567890');
  });

  test('A story is trending only when the API says so', () {
    expect(
      NewsArticle.fromJson({'id': 'a', 'isTrending': true}).isTrending,
      isTrue,
    );
    expect(NewsArticle.fromJson({'id': 'a'}).isTrending, isFalse);
    expect(
      NewsArticle.fromJson({'id': 'a', 'isTrending': 'true'}).isTrending,
      isFalse,
    );
  });

  testWidgets('A trending story carries the trending icon; others do not', (
    tester,
  ) async {
    await tester.pumpWidget(_view(_story));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsNothing);

    await tester.pumpWidget(
      _view(
        const NewsArticle(
          id: 'hot',
          title: 'A trending story',
          summary: '',
          source: 'Example source',
          url: 'https://example.com/hot',
          imageUrl: 'https://example.com/hot.jpg',
          category: 'News',
          isTrending: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsOneWidget);
    expect(find.bySemanticsLabel('Trending'), findsOneWidget);
    // On the photograph, not in the story panel.
    expect(
      find.descendant(
        of: find.byKey(ImmersiveArticleView.storyPanelKey),
        matching: find.byKey(ImmersiveArticleView.trendingBadgeKey),
      ),
      findsNothing,
    );
    expect(
      tester.getRect(find.byKey(ImmersiveArticleView.trendingBadgeKey)).bottom,
      lessThan(
        tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey)).top,
      ),
    );
    // With no chronology there is nothing to open: a label, not a link.
    expect(find.textContaining('Story so far'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  Future<void> showTrending(
    WidgetTester tester,
    Size size, {
    int? likes,
    int? dislikes,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: ImmersiveArticleView(
            article: const NewsArticle(
              id: 'hot-incident',
              title: 'A trending story with a chronology',
              summary: '',
              source: 'Example source',
              url: 'https://example.com/hot-incident',
              imageUrl: 'https://example.com/hot-incident.jpg',
              category: 'News',
              isTrending: true,
              incidentId: 'incident-1',
              eventCount: 4,
            ),
            colors: AppColorScheme.dark,
            isLiked: false,
            isSaved: false,
            likeCount: likes,
            dislikeCount: dislikes,
            onLike: () {},
            onSave: () {},
            onDislike: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('Trending sits on the photo, level with the actions', (
    tester,
  ) async {
    await showTrending(tester, const Size(390, 844), likes: 2);
    final trending = tester.getRect(
      find.byKey(ImmersiveArticleView.trendingBadgeKey),
    );
    final like = tester.getRect(find.byTooltip('Like (2)'));
    expect(trending.right, lessThan(like.left));
    expect(trending.center.dy, moreOrLessEquals(like.center.dy, epsilon: 2));
    expect(
      trending.bottom,
      lessThan(
        tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey)).top,
      ),
    );
    // The chronology keeps its own line, with nothing ahead of it.
    expect(find.text('Story so far · 4 developments'), findsOneWidget);
    expect(find.byIcon(Icons.timeline), findsOneWidget);
  });

  testWidgets('With no room beside wide totals, trending steps up above them', (
    tester,
  ) async {
    await showTrending(
      tester,
      const Size(320, 568),
      likes: 12500,
      dislikes: 9800,
    );
    final trending = tester.getRect(
      find.byKey(ImmersiveArticleView.trendingBadgeKey),
    );
    final like = tester.getRect(find.byTooltip('Like (12500)'));
    expect(trending.overlaps(like), isFalse);
    expect(trending.bottom, lessThan(like.top));
    expect(trending.top, greaterThan(0));
    expect(find.byTooltip('Like (12500)').hitTestable(), findsOneWidget);
  });

  testWidgets('The trending line keeps tracing while the story is open', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ImmersiveArticleView(
            article: NewsArticle(
              id: 'hot',
              title: 'A trending story',
              summary: '',
              source: 'Example source',
              url: 'https://example.com/hot',
              category: 'News',
              isTrending: true,
            ),
            colors: AppColorScheme.light,
            isLiked: false,
            isSaved: false,
            onLike: _noop,
            onSave: _noop,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    // Not a couple of passes: still tracing well after it began.
    await tester.pump(const Duration(seconds: 10));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('With animations off the trending line is simply drawn', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(
        const NewsArticle(
          id: 'hot',
          title: 'A trending story',
          summary: '',
          source: 'Example source',
          url: 'https://example.com/hot',
          category: 'News',
          isTrending: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  test('A dislike sends the story, so the profile can list it', () async {
    final client = _RecordingClient();
    final repo = NewsInteractionRepository(client);

    await repo.setDisliked(_story, true);
    await repo.setDisliked(_story, false);

    expect(client.posts.single.$1, '/api/NewsInteractions/disliked');
    expect(client.posts.single.$2['articleId'], _story.id);
    expect(client.posts.single.$2['title'], _story.title);
    expect(
      client.deletes.single,
      '/api/NewsInteractions/disliked/disliked-one',
    );
  });

  testWidgets("The disliked list shows the reader's disliked stories", (
    tester,
  ) async {
    final repo = _Disliked();
    final bloc = ReelBloc(_Feed(), repo);
    addTearDown(bloc.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: SavedArticlesPage(
            kind: ArticleListKind.disliked,
            repository: repo,
          ),
        ),
      ),
    );
    // Not pumpAndSettle: the light sweeps for as long as a row's photo is
    // awaited.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Disliked'), findsOneWidget);
    expect(find.text(_story.title), findsOneWidget);
    expect(find.byTooltip('Remove dislike'), findsOneWidget);
  });
}

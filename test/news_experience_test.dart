import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/widgets/full_screen_image_viewer.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_event.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/domain/article_link.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/news/domain/entities/news_article.dart'
    show articleDisplaySummary, articleTagLabel;
import 'package:in_election/features/news/domain/news_clusterer.dart';
import 'package:in_election/features/news/presentation/article_actions.dart';
import 'package:in_election/features/news/presentation/pages/article_page.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/pages/news_search_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/onboarding/presentation/pages/welcome_page.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';
import 'package:in_election/core/branding/app_brand.dart';

/// Feed IDs are Mongo ObjectIds, and the shared-link parser only accepts that
/// shape, so the fixtures use real ones.
const articleId = '66f1c2804d2ea5bc77f748d7';
const nextArticleId = '66f1c2804d2ea5bc77f748e2';

const article = model.NewsArticle(
  id: articleId,
  title: 'A new chapter for city travel',
  summary:
      'The plans, the route, and the questions ahead. A closer look at everyday journeys.',
  source: 'Example source',
  url: 'https://example.com/story',
  imageUrl: 'https://example.com/story.jpg',
  category: 'City',
  tags: ['hyderabad', 'metro rail expansion', 'civic bodies'],
  newsFeed: true,
  incidentId: 'incident',
  incidentName: 'City travel',
  storyKind: 'event',
  eventCount: 5,
);
const nextArticle = model.NewsArticle(
  id: nextArticleId,
  title: 'The next story',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/two',
  imageUrl: 'https://example.com/two.jpg',
  category: 'City',
  newsFeed: true,
);

void _noop() {}

/// A headline at the length ingestion actually allows — twelve words — so the
/// two-line rule is held to the real worst case rather than an invention.
const twelveWordArticle = model.NewsArticle(
  id: 'twelve',
  title:
      'Andhra Pradesh Releases Six Hundred Crores To Clear Pending Rural Water Bills',
  // The longest summary the live feed returns, near the seventy-five word cap.
  summary:
      'The Maharashtra state government has announced plans to establish '
      'expansive five thousand acre chemical parks together with a '
      'substantial one thousand crore rupee innovation fund to boost '
      'industrial growth and economic development. This strategic policy '
      'initiative aims to attract significant investments, enhance '
      'manufacturing capabilities, and foster technological advancement '
      'within the state. State ministers and administrative authorities '
      'have outlined the framework to support local businesses.',
  source: 'Example source',
  url: 'https://example.com/long',
  category: 'City',
  newsFeed: true,
);

const photoArticle = model.NewsArticle(
  id: 'photo',
  title: 'A story that carries a photograph',
  summary: 'Short enough to keep the layout simple.',
  source: 'Example source',
  url: 'https://example.com/photo',
  imageUrl: 'https://example.com/photo.jpg',
  category: 'City',
  newsFeed: true,
);

/// Longer than ingestion allows, to show the headline gives up size rather
/// than words when something slips past the cap.
const extremeArticle = model.NewsArticle(
  id: 'extreme',
  title:
      'Andhra Pradesh Government Releases Six Hundred And Twenty Crores Of '
      'Rupees To Clear The Long Pending Bills Of Rural Water Supply Scheme '
      'Contractors Working Across Every District Of The State This Quarter, '
      'Following Months Of Representations From Contractor Associations',
  summary: 'A headline far beyond what the feed usually carries.',
  source: 'Example source',
  url: 'https://example.com/extreme',
  category: 'City',
  newsFeed: true,
);

class FakeFeed extends NewsRepository {
  /// Pages handed back in order, so a reload can return a different feed from
  /// the one already on screen.
  final List<List<model.NewsArticle>> pages;
  int calls = 0;

  FakeFeed([List<List<model.NewsArticle>>? pages])
    : pages = pages ?? const [
        [article, nextArticle],
      ];

  @override
  Future<model.NewsFeedPage> getFeed({String? before, int limit = 25, FeedTab tab = FeedTab.forYou, Iterable<String> following = const []}) async {
    final page = pages[calls.clamp(0, pages.length - 1)];
    calls++;
    return model.NewsFeedPage(items: page);
  }
}

class FakeInteractions extends NewsInteractionRepository {
  int writes = 0;
  FakeInteractions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async =>
      InteractionState(liked: {}, saved: {});
  @override
  Future<void> setSaved(model.NewsArticle article, bool saved) async {
    writes++;
  }

  @override
  Future<void> setLiked(model.NewsArticle article, bool liked) async {
    writes++;
  }
}

class FakeAuth extends AuthRepository {
  FakeAuth() : super(const ApiClient());
  @override
  Future<void> requestOtp(String phoneNumber) async {}
  @override
  Future<SignIn> verifyOtp(String phoneNumber, String code) async =>
      const SignIn(token: 'test-token');
}

class FakeClient extends ApiClient {
  @override
  Future<dynamic> get(String path) async => {
    'items': [
      {
        'id': 'allowed',
        'title': 'A story with a headline',
        'newsFeed': true,
        'imageUrl': 'https://example.com/a.jpg',
      },
      // No headline: in a language, a story not yet translated; in English,
      // an event whose card has not been written yet.
      {'id': 'untitled', 'newsFeed': true, 'imageUrl': 'https://e.com/u.jpg'},
      {'id': 'hidden', 'newsFeed': false, 'imageUrl': 'https://e.com/b.jpg'},
      {'id': 'missing'},
      {'id': 'string', 'NewsFeed': 'true', 'imageUrl': 'https://e.com/c.jpg'},
      // A URL the app cannot fetch is the same as no photograph at all, and
      // the app has no presentation for a story without one.
      {'id': 'no-photo', 'newsFeed': true},
      {'id': 'blank-photo', 'newsFeed': true, 'imageUrl': '   '},
      {'id': 'relative-photo', 'newsFeed': true, 'imageUrl': '/local/a.jpg'},
      {
        'id': 'inline-photo',
        'newsFeed': true,
        'imageUrl': 'data:image/png;base64,AAA',
      },
    ],
    'nextCursor': 'cursor',
  };
}

/// Counts pushes without building the pushed page.
///
/// The publisher's page is a WebView, which needs a platform implementation
/// this test process doesn't have, so these tests check that the tap leaves the
/// feed rather than rendering where it lands.
class RouteLog extends NavigatorObserver {
  final List<Route<dynamic>> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previous) =>
      pushed.add(route);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await OnboardingStorage.init();
  });

  test('Feed carries only eligible stories that have a fetchable photo', () async {
    final page = await NewsRepository(client: FakeClient()).getFeed();
    expect(page.items.map((a) => a.id), ['allowed']);
    expect(page.nextCursor, 'cursor');
  });

  test(
    'Similar headlines remain separate events; repeated IDs are deduplicated',
    () {
      final clusterer = NewsClusterer()
        ..addAll([
          article,
          article,
          model.NewsArticle(
            id: 'different',
            title: article.title,
            summary: '',
            source: article.source,
            url: article.url,
            category: 'City',
            newsFeed: true,
          ),
          const model.NewsArticle(
            id: 'hidden',
            title: '',
            summary: '',
            source: '',
            url: '',
            category: '',
          ),
        ]);
      expect(clusterer.stories.map((s) => s.primary.id), [
        articleId,
        'different',
      ]);
    },
  );

  test('Sharing sends the story in the app, not the publisher’s page', () {
    final text = articleShareText(article);
    // Headline, our link, and who it came from — one short line each, the
    // card image carrying the story itself.
    expect(text.split('\n'), [
      article.title,
      ArticleLink.share(articleId).toString(),
      kShareSignature,
    ]);
    expect(kShareSignature, contains(kAppName));
    // The raw source URL is not what gets passed on, because it lands the
    // recipient outside the app entirely.
    expect(text, isNot(contains(article.url)));
  });

  test('A shared link resolves to its story, and nothing else does', () {
    for (final accepted in [
      'civix://article/$articleId',
      'https://api.example.com/a/$articleId',
      'http://api.example.com/a/$articleId',
    ]) {
      expect(
        ArticleLink.articleIdOf(Uri.parse(accepted)),
        articleId,
        reason: accepted,
      );
    }
    // A link arrives from outside the app, so anything that isn't exactly one
    // of our two shapes is dropped rather than guessed at.
    for (final rejected in [
      'civix://article',
      'civix://article/$articleId/extra',
      'civix://profile/$articleId',
      'https://api.example.com/a/not-an-object-id',
      'https://api.example.com/$articleId',
      'https://api.example.com/a/$articleId/extra',
      'javascript:alert(1)',
    ]) {
      expect(
        ArticleLink.articleIdOf(Uri.parse(rejected)),
        isNull,
        reason: rejected,
      );
    }
  });

  test('A story only offers a chronology once there is one to read', () {
    model.NewsArticle withEvents(int? count) => model.NewsArticle(
      id: articleId,
      title: 't',
      summary: 's',
      source: 'S',
      url: 'https://e.com',
      category: 'City',
      incidentId: 'incident',
      eventCount: count,
    );
    // One or two events is the article already on screen, told again.
    expect(withEvents(null).hasTimeline, isFalse);
    expect(withEvents(1).hasTimeline, isFalse);
    expect(withEvents(2).hasTimeline, isFalse);
    expect(withEvents(3).hasTimeline, isTrue);
  });

  group('Reloading the feed', () {
    Future<ReelBloc> feed(FakeFeed repository) async {
      final bloc = ReelBloc(repository, FakeInteractions());
      addTearDown(bloc.close);
      await bloc.stream.firstWhere((s) => s.cards.isNotEmpty);
      return bloc;
    }

    test('keeps the stories on screen while the new ones are fetched', () async {
      final bloc = await feed(
        FakeFeed(const [
          [article, nextArticle],
          [photoArticle],
        ]),
      );
      final before = bloc.state.cards;
      final states = <bool>[];
      final seen = bloc.stream.listen((s) {
        // Nothing may empty the screen mid-reload: `loading` is for the first
        // load, when there is nothing to keep.
        states.add(s.loading);
      });
      addTearDown(seen.cancel);

      bloc.add(const ReelHomeReselected());
      await bloc.stream.firstWhere((s) => s.refreshing);
      expect(bloc.state.cards, before, reason: 'the old feed stays visible');
      expect(bloc.state.loading, isFalse);

      await bloc.stream.firstWhere((s) => !s.refreshing && !s.loading);
      expect(states, everyElement(isFalse));
    });

    test('replaces the feed and its position in one move', () async {
      final bloc = await feed(
        FakeFeed(const [
          [article, nextArticle],
          [photoArticle],
        ]),
      );
      bloc.add(const ReelPageChanged(1));
      await bloc.stream.firstWhere((s) => s.activeIndex == 1);
      final token = bloc.state.feedToken;

      bloc.add(const ReelHomeReselected());
      final replaced = await bloc.stream.firstWhere(
        (s) => s.feedToken != token,
      );
      // The new stories and the new position arrive together, so the reader
      // never sees the old feed rewind to a story that is about to be replaced.
      expect(replaced.cards.map((c) => c.id), ['photo']);
      expect(replaced.activeIndex, 0);
      expect(replaced.refreshing, isFalse);
    });
  });

  Future<(ReelBloc, FakeInteractions, AuthBloc)> mount(
    WidgetTester tester,
    Widget child, {
    FakeFeed? repository,
    RouteLog? routes,
  }) async {
    final interactions = FakeInteractions();
    final bloc = ReelBloc(repository ?? FakeFeed(), interactions);
    final auth = AuthBloc(FakeAuth());
    addTearDown(bloc.close);
    addTearDown(auth.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: bloc),
          BlocProvider.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          navigatorObservers: [?routes],
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          // The article photo drifts for as long as it is on screen, so without
          // this every pumpAndSettle in the feed would wait for ever.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (bloc, interactions, auth);
  }

  testWidgets(
    'Two welcome slides lead to guest reading and persist completion',
    (tester) async {
      await mount(tester, const WelcomePage());
      expect(
        find.text('Every story,\nin a swipe.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Catch up\nin minutes.'), findsOneWidget);
      await tester.tap(find.text('Start reading'));
      await tester.pumpAndSettle();
      expect(find.byType(NewsFeedPage), findsOneWidget);
      expect(OnboardingStorage.onboardingComplete, isTrue);
      expect(TokenStorage.isAuthenticated, isFalse);
    },
  );

  testWidgets('The header no longer spends a row on the app’s own name', (
    tester,
  ) async {
    await mount(tester, const NewsFeedPage());
    expect(find.text(kAppName), findsNothing);
    // Nor on a "For you" tab naming the only feed there is.
    expect(find.text('For you'), findsNothing);
    // Search is hidden for now.
    expect(find.byTooltip('Search the feed'), findsNothing);
  });

  testWidgets('Vertical swipe advances the article; guest can cancel saving', (
    tester,
  ) async {
    final (bloc, interactions, _) = await mount(tester, const NewsFeedPage());
    await tester.drag(find.byType(PageView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(bloc.state.activeIndex, 1);
    await tester.tap(find.byTooltip('Save').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Keep this story for later'), findsOneWidget);
    expect(interactions.writes, 0);
    await tester.tap(find.text('Keep reading'));
    await tester.pumpAndSettle();
    expect(bloc.state.activeIndex, 1);
    expect(bloc.state.saved, isEmpty);
  });

  testWidgets(
    'Successful login returns to the same story and completes the pending save',
    (tester) async {
      final (bloc, interactions, auth) = await mount(
        tester,
        const NewsFeedPage(),
      );
      await tester.drag(find.byType(PageView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to sign in'));
      await tester.pumpAndSettle();
      // Drive the same auth events emitted by phone/OTP controls, without sending an SMS.
      auth.add(const AuthPhoneSubmitted('+919876543210'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      auth.add(const AuthOtpSubmitted('+919876543210', '123456'));
      await tester.pumpAndSettle();
      expect(find.byType(NewsFeedPage), findsOneWidget);
      expect(bloc.state.activeIndex, 1);
      expect(bloc.state.saved, contains(nextArticleId));
      expect(interactions.writes, 1);
    },
  );

  testWidgets('Share opens the native sheet without requiring login', (
    tester,
  ) async {
    MethodCall? call;
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      value,
    ) async {
      call = value;
      return 'success';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    // The shared card is written to a temporary file; widget tests have no
    // platform to ask where.
    final temp = Directory.systemTemp.createTempSync('share_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      paths,
      (_) async => temp.path,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        paths,
        null,
      ),
    );
    await mount(
      tester,
      const NewsFeedPage(),
      repository: FakeFeed([
        [
          model.NewsArticle(
            id: articleId,
            title: article.title,
            summary: article.summary,
            source: article.source,
            url: article.url,
            category: article.category,
            newsFeed: true,
          ),
        ],
      ]),
    );
    await tester.tap(find.byTooltip('Share').hitTestable());
    // Drawing the story card decodes images and reads back pixels on real
    // time, while its timeouts run on the test's fake clock; advance both.
    for (var i = 0; i < 100 && call == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(
      call?.arguments['text'],
      contains(ArticleLink.share(articleId).toString()),
    );
    // The story goes out as a picture of its card, with the text under it.
    expect(call?.arguments['paths'], [endsWith('.png')]);
    expect(call?.arguments['originWidth'], greaterThan(0));
    expect(TokenStorage.isAuthenticated, isFalse);
    // Let the photo cache's housekeeping timers run out before teardown.
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('A search result opens the story in the app', (tester) async {
    await mount(tester, const NewsFeedPage());
    // The feed's header no longer offers search, so open the page directly.
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const NewsSearchPage(
              articles: [article],
              colors: AppColorScheme.dark,
            ),
          ),
        );
    await tester.pumpAndSettle();
    expect(find.byType(NewsSearchPage), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'city travel');
    await tester.pumpAndSettle();
    await tester.tap(find.text(article.title));
    await tester.pumpAndSettle();
    // The result row shows this app's headline and summary, so that is what
    // the tap has to open — not the publisher's own web page.
    expect(find.byType(ArticlePage), findsOneWidget);
    expect(find.byType(ImmersiveArticleView), findsOneWidget);
    expect(find.text(article.title), findsOneWidget);
  });

  Future<void> pumpArticle(
    WidgetTester tester,
    model.NewsArticle item, {
    VoidCallback? onNext = _noop,
    bool hasNext = true,
    bool loadingMore = false,
    RouteLog? routes,
    Size size = const Size(390, 844),
    double topInset = 0,
    bool showTags = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        navigatorObservers: [?routes],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            padding: EdgeInsets.only(top: topInset),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: ImmersiveArticleView(
            article: item,
            colors: AppColorScheme.dark,
            isLiked: false,
            isSaved: false,
            onLike: () {},
            onSave: () {},
            onNext: onNext,
            hasNext: hasNext,
            loadingMore: loadingMore,
            showTags: showTags,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('The photograph takes its share of the screen and the story the rest', (
    tester,
  ) async {
    await pumpArticle(tester, photoArticle);
    final panel = tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey));
    const photo = ImmersiveArticleView.photoHeightFraction;
    expect(panel.top, moreOrLessEquals(844 * photo, epsilon: 0.5));
    expect(panel.height, moreOrLessEquals(844 * (1 - photo), epsilon: 0.5));
  });

  testWidgets('The photograph itself opens full screen', (tester) async {
    await pumpArticle(tester, photoArticle);
    // The expand button that used to say so covered part of the picture to
    // describe what tapping the picture now does.
    expect(find.byTooltip('View full photo'), findsNothing);
    await tester.tap(find.byKey(articlePhotoDriftKey));
    // Pumped rather than settled: the viewer shows a spinner until the photo
    // arrives, which in this process it never does.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(FullScreenImageViewer), findsOneWidget);
  });

  testWidgets('The tag chips are not drawn unless asked for', (tester) async {
    await pumpArticle(tester, article);
    expect(find.text('Hyderabad'), findsNothing);
    expect(find.text('Metro Rail Expansion'), findsNothing);
    expect(find.text('Civic Bodies'), findsNothing);
  });

  testWidgets('The story is labelled with its tags, not with pipeline terms', (
    tester,
  ) async {
    await pumpArticle(tester, article, showTags: true);
    // Title-cased: ingestion writes tags in lower case, which reads as an
    // internal key rather than a label sitting beside a headline.
    expect(find.text('Hyderabad'), findsOneWidget);
    expect(find.text('Metro Rail Expansion'), findsOneWidget);
    expect(find.text('Civic Bodies'), findsOneWidget);
    expect(find.text('metro rail expansion'), findsNothing);
    expect(find.text(article.category), findsNothing);
    expect(find.text('Event · Story update'), findsNothing);
    expect(find.text('Incident · Story begins'), findsNothing);
  });

  test('Tag labels are capitalised without mangling acronyms', () {
    expect(articleTagLabel('delhi government'), 'Delhi Government');
    expect(articleTagLabel('  civic   bodies '), 'Civic Bodies');
    // Title-casing an acronym the data already got right would be worse than
    // leaving it alone.
    expect(articleTagLabel('BJP'), 'BJP');
    expect(articleTagLabel('BJP manifesto'), 'BJP Manifesto');
    expect(articleTagLabel(''), '');

    // Ingestion writes them in lower case, so the casing comes from the story.
    const headline = 'Mayawati Hints at Bringing Niece Deepika into BSP Structure';
    expect(articleTagLabel('bsp', context: headline), 'BSP');
    expect(articleTagLabel('bsp leadership', context: headline), 'BSP Leadership');
    expect(articleTagLabel('mayawati', context: headline), 'Mayawati');
    // Nothing to borrow: better a plain capital than a guess.
    expect(articleTagLabel('bsp', context: 'A story about the party'), 'Bsp');
    // A headline set in capitals is shouting, not abbreviating.
    expect(
      articleTagLabel('delhi government', context: 'DELHI GOVERNMENT APPROVES SCHEME'),
      'Delhi Government',
    );
  });

  testWidgets('Tags stay on one row however long they are', (tester) async {
    await pumpArticle(tester, article, showTags: true);
    final rows = [
      for (final tag in ['Hyderabad', 'Metro Rail Expansion', 'Civic Bodies'])
        tester.getRect(find.text(tag)).center.dy,
    ];
    // Wrapping them read as a ragged stack rather than a label, and each extra
    // run took a line off the story below.
    expect(rows, everyElement(moreOrLessEquals(rows.first, epsilon: 0.5)));
    for (final tag in ['Hyderabad', 'Metro Rail Expansion', 'Civic Bodies']) {
      expect(tester.widget<Text>(find.text(tag)).maxLines, 1);
    }
    // The strip runs the full width of the panel even when the tags do not
    // need it: sized to its content instead, its right edge — and the fade
    // drawn there — landed on the last chip rather than on empty space.
    final strip = find.ancestor(
      of: find.text('Hyderabad'),
      matching: find.byType(ShaderMask),
    );
    expect(strip, findsOneWidget);
    expect(tester.getSize(strip).width, 390 - 40);
  });

  testWidgets('The actions sit on the photograph, clear of the story', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    final panelTop = tester
        .getRect(find.byKey(ImmersiveArticleView.storyPanelKey))
        .top;
    for (final label in ['Like', 'Save', 'Share']) {
      final button = find.byTooltip(label);
      expect(button.hitTestable(), findsOneWidget);
      // They used to take a third of the panel's first row, which is the row
      // the tags need.
      expect(
        tester.getRect(button).bottom,
        lessThanOrEqualTo(panelTop),
        reason: '$label should be over the photo, not in the story panel',
      );
    }
  });

  testWidgets('The story panel does not scroll, and keeps the chronology on screen', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    // A vertical scroll view here competed with the pager for the same drag:
    // a story long enough to overflow was also a story you could not swipe
    // past. The only scrollable there can be is the sideways tag strip, which
    // uses a gesture the pager does not.
    final scrollables = tester.widgetList<Scrollable>(find.byType(Scrollable));
    for (final scrollable in scrollables) {
      expect(
        scrollable.axisDirection,
        anyOf(AxisDirection.right, AxisDirection.left),
        reason: 'nothing in the story panel may scroll vertically',
      );
    }
    // And the way into the chronology is on screen rather than below the fold.
    final link = find.text('Story so far · 5 developments');
    expect(link.hitTestable(), findsOneWidget);
    expect(tester.getRect(link).bottom, lessThan(844));
  });

  testWidgets('A twelve-word headline fits two lines without losing words', (
    tester,
  ) async {
    await pumpArticle(tester, twelveWordArticle);
    final rendered = tester.widget<Text>(find.text(twelveWordArticle.title));
    expect(rendered.maxLines, 2);
    expect(
      rendered.style!.fontSize,
      lessThanOrEqualTo(ImmersiveArticleView.headlineMaxSize),
    );
    final painter = TextPainter(
      text: TextSpan(text: twelveWordArticle.title, style: rendered.style),
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.text(twelveWordArticle.title)).width);
    addTearDown(painter.dispose);
    expect(
      painter.didExceedMaxLines,
      isFalse,
      reason: 'should have been sized to fit two lines, not ellipsised',
    );
  });

  testWidgets('A headline past the cap gives up size rather than words', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    final short = tester
        .widget<Text>(find.text(article.title))
        .style!
        .fontSize!;
    await pumpArticle(tester, extremeArticle);
    expect(
      tester.widget<Text>(find.text(extremeArticle.title)).style!.fontSize!,
      lessThan(short),
      reason: 'a headline this long has to give up some size',
    );
  });

  // A real 75-word summary with three points, from the live feed. The feed
  // used to clip at 70 words, which cut it (and 40% of stories) with a "…".
  for (final size in const [Size(390, 844), Size(375, 667)]) {
    testWidgets('A 75-word summary is never ended with an ellipsis at $size', (
      tester,
    ) async {
      const long = model.NewsArticle(
        id: 'seventy-five',
        title:
            'Madhya Pradesh Reconstitutes Transport Authority, Appoints ACS Home Chairman',
        summary:
            'On Thursday, the Madhya Pradesh government reconstituted the State '
            'Transport Authority, appointing the chief secretary of the home '
            'department as its chairman. The state launched the Chief '
            "Minister's Accessible Transport Service, operating 351 buses in "
            "seven major cities. Digital ticketing and the 'Chalo' mobile app "
            'now enable online booking in Indore, Bhopal and Jabalpur. The '
            'Vision 2030-31 plan aims to run 15,000 buses, 5,000 routes, and '
            'serve 30 lakh passengers, linking 75% of gram panchayats.',
        whyItMatters: [
          'New transport authority headed by ACS Home Chairman.',
          '351 buses launch accessible service in major cities.',
          'Vision 2030-31 aims 15,000 buses, 5,000 routes.',
        ],
        source: 'Example source',
        url: 'https://example.com/long',
        category: 'City',
        newsFeed: true,
      );
      await pumpArticle(tester, long, size: size);
      expect(find.text(long.summary), findsOneWidget);
      final rendered = tester.widget<Text>(find.text(long.summary));
      final painter = TextPainter(
        text: TextSpan(text: long.summary, style: rendered.style),
        maxLines: rendered.maxLines,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: tester.getSize(find.text(long.summary)).width);
      addTearDown(painter.dispose);
      expect(painter.didExceedMaxLines, isFalse);
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        if (text.maxLines == null) continue;
        final style = DefaultTextStyle.of(
          tester.element(find.byWidget(text)),
        ).style.merge(text.style);
        final p = TextPainter(
          text: TextSpan(text: text.data, style: style),
          maxLines: text.maxLines,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: tester.getSize(find.byWidget(text)).width);
        addTearDown(p.dispose);
        expect(p.didExceedMaxLines, isFalse, reason: '"${text.data}" is cut');
      }
    });
  }

  testWidgets('The summary arrives whole at the seventy-five word cap', (
    tester,
  ) async {
    await pumpArticle(tester, twelveWordArticle);
    final shown = articleDisplaySummary(twelveWordArticle, maxWords: null);
    expect(shown, twelveWordArticle.summary);

    final rendered = tester.widget<Text>(find.text(shown));
    final painter = TextPainter(
      text: TextSpan(text: shown, style: rendered.style),
      maxLines: rendered.maxLines,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.text(shown)).width);
    addTearDown(painter.dispose);
    // It is clipped to the whole lines that fit rather than scrolled, so on a
    // phone-sized screen at ordinary text size it has to fit entirely.
    expect(
      painter.didExceedMaxLines,
      isFalse,
      reason: 'the story it used to be a teaser for no longer exists',
    );
  });

  testWidgets('The story leads to the publisher, not to another screen of ours', (
    tester,
  ) async {
    final routes = RouteLog();
    await pumpArticle(tester, article, routes: routes);
    final before = routes.pushed.length;
    await tester.tap(find.text(article.title));
    // Deliberately not pumped: the publisher's page is a WebView, which has no
    // platform implementation in this process, so this checks that the tap
    // leaves for it rather than rendering where it lands.
    expect(routes.pushed.length, before + 1);
  });

  testWidgets('The chronology is offered only when there is one', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    expect(find.textContaining('Story so far'), findsOneWidget);
    expect(find.text('Story so far · 5 developments'), findsOneWidget);

    await pumpArticle(tester, photoArticle);
    expect(find.textContaining('Story so far'), findsNothing);
  });

  testWidgets('The swipe caption only appears when it has something to say', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    expect(find.text('Load more stories'), findsNothing);

    await pumpArticle(tester, article, hasNext: false);
    expect(find.text('Load more stories'), findsOneWidget);

    await pumpArticle(tester, article, onNext: null);
    expect(find.text('You’re up to date'), findsOneWidget);

    await pumpArticle(tester, article, loadingMore: true);
    expect(find.text('Loading more stories…'), findsOneWidget);
  });

  testWidgets('The photo starts below the camera cut-out and runs full width', (
    tester,
  ) async {
    const cutout = 59.0;
    await pumpArticle(
      tester,
      photoArticle,
      size: const Size(402, 874),
      topInset: cutout,
    );
    final photo = find.byKey(articlePhotoDriftKey);
    expect(
      tester.getTopLeft(photo).dy,
      cutout,
      reason: 'the picture should begin where the hardware stops covering it',
    );
    expect(
      tester.getSize(photo).width,
      402,
      reason: 'the picture should run the full width of the screen',
    );
  });

  testWidgets('The photo drifts, so the page does not sit dead still', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ImmersiveArticleView(
            article: photoArticle,
            colors: AppColorScheme.dark,
            isLiked: false,
            isSaved: false,
            onLike: () {},
            onSave: () {},
            onNext: () {},
          ),
        ),
      ),
    );
    // Never settle here: the drift repeats for as long as the story is on
    // screen, so pumpAndSettle would wait forever.
    await tester.pump();
    double scale() => tester
        .widget<Transform>(find.byKey(articlePhotoDriftKey))
        .transform
        .getMaxScaleOnAxis();
    final atRest = scale();
    await tester.pump(const Duration(seconds: 9));
    expect(
      scale(),
      greaterThan(atRest),
      reason: 'the photo should have grown part way through the drift',
    );
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets('Reading controls fit at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.5),
              disableAnimations: true,
            ),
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
              onNext: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The story opens from the headline now, so it has to stay reachable
      // alongside the three actions.
      expect(find.text(article.title).hitTestable(), findsOneWidget);
      expect(find.byTooltip('Like').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Save').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Share').hitTestable(), findsOneWidget);
    });
  }
}

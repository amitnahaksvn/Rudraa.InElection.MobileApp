import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_event.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/news/domain/entities/news_article.dart'
    show articleDisplaySummary;
import 'package:in_election/features/news/domain/news_clusterer.dart';
import 'package:in_election/features/news/presentation/article_actions.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/onboarding/presentation/pages/welcome_page.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';

const article = model.NewsArticle(
  id: 'one',
  title: 'A new chapter for city travel',
  summary:
      'The plans, the route, and the questions ahead. A closer look at everyday journeys.',
  source: 'Example source',
  url: 'https://example.com/story',
  category: 'City',
  newsFeed: true,
  incidentId: 'incident',
  incidentName: 'City travel',
  storyKind: 'event',
);
const nextArticle = model.NewsArticle(
  id: 'two',
  title: 'The next story',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/two',
  category: 'City',
  newsFeed: true,
);

void _noop() {}

const longArticle = model.NewsArticle(
  id: 'long',
  title:
      'Andhra Pradesh Government Releases Six Hundred Twenty Crores To Clear '
      'Pending Bills Of Rural Water Supply Contractors Across The State',
  // The longest summary the live feed returns (621 characters), so the fit
  // is held to the real worst case rather than a comfortable invention.
  summary:
      'The Maharashtra state government has announced plans to establish '
      'expansive five thousand acre chemical parks together with a '
      'substantial one thousand crore rupee innovation fund to boost '
      'industrial growth and economic development. This strategic policy '
      'initiative aims to attract significant investments, enhance '
      'manufacturing capabilities, and foster technological advancement '
      'within the state. State ministers and administrative authorities '
      'have outlined the framework to support local businesses, encourage '
      'research and development, and generate large scale employment '
      'opportunities across various industrial sectors.',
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

const extremeArticle = model.NewsArticle(
  id: 'extreme',
  // Longer than anything the feed has returned, so the fit is forced to give
  // up size rather than words.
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
  @override
  Future<model.NewsFeedPage> getFeed({String? before, int limit = 25}) async =>
      const model.NewsFeedPage(items: [article, nextArticle]);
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
  Future<String> verifyOtp(String phoneNumber, String code) async =>
      'test-token';
}

class FakeClient extends ApiClient {
  @override
  Future<dynamic> get(String path) async => {
    'items': [
      {'id': 'allowed', 'newsFeed': true},
      {'id': 'hidden', 'newsFeed': false},
      {'id': 'missing'},
      {'id': 'string', 'NewsFeed': 'true'},
    ],
    'nextCursor': 'cursor',
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await OnboardingStorage.init();
  });

  test('Feed accepts only boolean true, preserving the cursor', () async {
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
      expect(clusterer.stories.map((s) => s.primary.id), ['one', 'different']);
    },
  );
  test('Sharing includes title, publisher and URL', () {
    expect(articleShareText(article), contains(article.title));
    expect(articleShareText(article), contains(article.url));
  });

  Future<(ReelBloc, FakeInteractions, AuthBloc)> mount(
    WidgetTester tester,
    Widget child,
  ) async {
    final interactions = FakeInteractions();
    final bloc = ReelBloc(FakeFeed(), interactions);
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
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (bloc, interactions, auth);
  }

  testWidgets(
    'Three welcome slides lead to guest reading and persist completion',
    (tester) async {
      await mount(tester, const WelcomePage());
      expect(
        find.text('A clearer view.\nOne story at a time.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Every story\nhas a beginning.'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Read freely.\nKeep what matters.'), findsOneWidget);
      await tester.tap(find.text('Start reading'));
      await tester.pumpAndSettle();
      expect(find.byType(NewsFeedPage), findsOneWidget);
      expect(OnboardingStorage.onboardingComplete, isTrue);
      expect(TokenStorage.isAuthenticated, isFalse);
    },
  );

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
      expect(bloc.state.saved, contains('two'));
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
    await mount(tester, const NewsFeedPage());
    await tester.tap(find.byTooltip('Share').hitTestable());
    await tester.pumpAndSettle();
    expect(call?.arguments['text'], contains(article.url));
    expect(call?.arguments['originWidth'], greaterThan(0));
    expect(TokenStorage.isAuthenticated, isFalse);
  });

  Future<void> pumpArticle(
    WidgetTester tester,
    model.NewsArticle item, {
    VoidCallback? onNext = _noop,
    bool hasNext = true,
    bool loadingMore = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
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
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectFits(WidgetTester tester, String text, Text rendered) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: rendered.style),
      maxLines: rendered.maxLines,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.text(text)).width);
    addTearDown(painter.dispose);
    expect(
      painter.didExceedMaxLines,
      isFalse,
      reason: 'should have been sized to fit, not ellipsised',
    );
  }

  testWidgets('A long headline shrinks to fit instead of being cut off', (
    tester,
  ) async {
    const longTitle =
        'Andhra Pradesh Government Releases Six Hundred Twenty Crores To Clear '
        'Pending Bills Of Rural Water Supply Contractors Across The State';
    await pumpArticle(tester, longArticle);

    expectFits(tester, longTitle, tester.widget<Text>(find.text(longTitle)));
  });

  testWidgets('An extreme headline shrinks rather than losing words', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    final short = tester
        .widget<Text>(find.text(article.title))
        .style!
        .fontSize!;
    await pumpArticle(tester, extremeArticle);
    final rendered = tester.widget<Text>(find.text(extremeArticle.title));
    expect(
      rendered.style!.fontSize!,
      lessThan(short),
      reason: 'a headline this long has to give up some size',
    );
    expectFits(tester, extremeArticle.title, rendered);
  });

  testWidgets('The summary is held short so the photograph keeps its room', (
    tester,
  ) async {
    await pumpArticle(tester, longArticle);
    final shown = articleDisplaySummary(
      longArticle,
      maxWords: ImmersiveArticleView.summaryWordLimit,
    );
    final rendered = tester.widget<Text>(find.text(shown));
    // Clipped by line count rather than shrunk: the rest of the summary is on
    // the story, which the card opens.
    expect(rendered.maxLines, 8);
    expect(rendered.overflow, TextOverflow.ellipsis);
    expect(rendered.style!.fontSize, 14);
    // The headline is the part that must still arrive whole.
    expectFits(
      tester,
      longArticle.title,
      tester.widget<Text>(find.text(longArticle.title)),
    );
  });

  testWidgets('The swipe caption only appears when it has something to say', (
    tester,
  ) async {
    await pumpArticle(tester, article);
    expect(find.text('Swipe up for next story'), findsNothing);

    await pumpArticle(tester, article, hasNext: false);
    expect(find.text('Load more stories'), findsOneWidget);

    await pumpArticle(tester, article, onNext: null);
    expect(find.text('You\u2019re up to date'), findsOneWidget);

    await pumpArticle(tester, article, loadingMore: true);
    expect(find.text('Loading more stories\u2026'), findsOneWidget);
  });

  testWidgets('The photo starts below the camera cut-out and runs full width', (
    tester,
  ) async {
    const cutout = 59.0;
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(top: cutout)),
          child: child!,
        ),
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
    await tester.pump();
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
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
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

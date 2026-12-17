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
import 'package:in_election/features/ads/data/ads_config.dart';
import 'package:in_election/features/ads/data/direct_ads.dart';
import 'package:in_election/features/ads/data/feed_ad_pool.dart';
import 'package:in_election/features/ads/presentation/feed_ad_page.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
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
      model.NewsFeedPage(items: [for (var i = 0; i < 12; i++) _story(i)]);
}

class _Interactions extends NewsInteractionRepository {
  _Interactions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => InteractionState();
}

/// Records the ad events the app reports.
class _EventClient extends ApiClient {
  final posts = <Map<String, dynamic>>[];

  /// One running direct ad, for the real pool.
  @override
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) async => [
    {
      'id': 7,
      'advertiser': 'Direct advertiser',
      'title': 'A direct ad',
      'ctaLabel': 'Visit',
      'targetUrl': 'https://example.com',
    },
  ];
  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    posts.add(body);
    return null;
  }
}

/// Always has a direct ad ready, and counts how many it gave out.
class _Pool extends FeedAdPool {
  int taken = 0;
  @override
  FeedAd? take() {
    taken++;
    return DirectFeedAd(
      DirectAd(
        id: taken,
        advertiser: 'Advertiser $taken',
        title: 'Ad title $taken',
        ctaLabel: 'Learn more',
        targetUrl: Uri.parse('https://example.com'),
      ),
    );
  }

  @override
  void fill() => notifyListeners();
}

void main() {
  late _Pool pool;
  late _EventClient events;

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await OnboardingStorage.init();
    pool = _Pool();
    events = _EventClient();
    DirectAds.client = events;
    FeedAdPool.create = (_) => pool;
    AdsConfig.current.value = const AdsConfig(
      enabled: true,
      everyN: 5,
      tabs: {'all'},
      directEnabled: true,
    );
  });

  tearDown(() => AdsConfig.current.value = AdsConfig.off);

  Future<ReelBloc> mount(WidgetTester tester) async {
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
    await tester.pumpAndSettle();
    return bloc;
  }

  Future<void> swipeUp(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(0, -500));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'After every 5 stories comes an ad, and one swipe moves past it',
    (tester) async {
      final bloc = await mount(tester);
      for (var i = 1; i <= 4; i++) {
        await swipeUp(tester);
        expect(bloc.state.activeIndex, i);
      }
      expect(find.text('Story number 4'), findsOneWidget);

      await swipeUp(tester);
      expect(find.byKey(FeedAdPage.labelKey), findsOneWidget);
      expect(find.text('Ad title 1'), findsOneWidget);
      expect(bloc.state.activeIndex, 4, reason: 'an ad is not a story');

      await swipeUp(tester);
      expect(find.byKey(FeedAdPage.labelKey), findsNothing);
      expect(find.text('Story number 5'), findsOneWidget);
      expect(bloc.state.activeIndex, 5);

      // Swiping back down passes the same ad again: pages behind never move.
      await tester.drag(find.byType(PageView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('Ad title 1'), findsOneWidget);

      // Seen twice, counted twice; batched and sent a few seconds later.
      await tester.pump(const Duration(seconds: 11));
      expect(events.posts.single['events'], [
        {'adId': 1, 'kind': 'impression'},
        {'adId': 1, 'kind': 'impression'},
      ]);
    },
  );

  testWidgets('Tabs the configuration leaves out show no ads', (tester) async {
    AdsConfig.current.value = const AdsConfig(
      enabled: true,
      everyN: 5,
      tabs: {'good'},
      directEnabled: true,
    );
    await mount(tester);
    for (var i = 1; i <= 6; i++) {
      await swipeUp(tester);
    }
    expect(find.byKey(FeedAdPage.labelKey), findsNothing);
    expect(pool.taken, 0);
  });

  test('Vitals and Watch Next show no ads, whatever the configuration', () {
    const config = AdsConfig(
      enabled: true,
      tabs: {'all', 'following', 'top', 'good'},
      adMobEnabled: true,
      directEnabled: true,
    );
    expect(config.showsOn(FeedTab.forYou), isTrue);
    expect(config.showsOn(FeedTab.goodNews), isTrue);
    expect(config.showsOn(FeedTab.watchNext), isFalse);
    expect(config.showsOn(FeedTab.vitals), isFalse);
  });

  test('A pool of direct ads, ready at once, refills without re-entering '
      'whoever takes from it', () async {
    final pool = MixedFeedAdPool(
      const AdsConfig(
        enabled: true,
        directEnabled: true,
        directSharePercent: 100,
      ),
    );
    var taken = 0;
    var depth = 0;
    pool.addListener(() {
      depth++;
      expect(depth, 1, reason: 'notified from inside take()');
      if (taken < 5 && pool.take() != null) taken++;
      depth--;
    });
    pool.fill();
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(taken, 5);
    pool.dispose();
  });
}

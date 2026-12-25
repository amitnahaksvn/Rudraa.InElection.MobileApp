import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in_election/core/analytics/analytics.dart';
import 'package:in_election/core/analytics/error_reporter.dart';
import 'package:in_election/core/config/feature_flags.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/data_saver_storage.dart';
import 'package:in_election/core/storage/offline_feed_cache.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/candidates/data/repositories/candidate_repository.dart';
import 'package:in_election/features/candidates/domain/entities/candidate_detail.dart';
import 'package:in_election/features/candidates/presentation/pages/candidate_compare_page.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/event_insight.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/source_comparison_sheet.dart';
import 'package:in_election/features/pulse/presentation/voter_readiness_sheet.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_state.dart';

class _Sink implements AnalyticsSink {
  final events = <(String, Map<String, Object>)>[];
  final screens = <String>[];

  @override
  Future<void> log(String name, Map<String, Object> params) async =>
      events.add((name, params));

  @override
  Future<void> screen(String name) async => screens.add(name);

  @override
  Future<void> userProperty(String name, String? value) async {}
}

class _FailingNewsRepo extends NewsRepository {
  _FailingNewsRepo() : super(client: const ApiClient());

  @override
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async => throw Exception('offline');
}

class _NoopInteractions extends NewsInteractionRepository {
  _NoopInteractions() : super(const ApiClient());

  @override
  Future<InteractionState> getState() async => InteractionState();

  @override
  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async =>
      {};
}

NewsArticle _sampleArticle({String id = '6afb6744dd6f0ff7c88a096c'}) =>
    NewsArticle(
      id: id,
      newsFeed: true,
      title: 'Parliament passes key electoral reform bill',
      summary: 'Summary of the bill and its provisions.',
      source: 'The Hindu',
      url: 'https://www.thehindu.com/news/national/example',
      imageUrl: 'https://cdn.example.com/full.jpg',
      thumbnailUrl: 'https://cdn.example.com/thumb.jpg',
      category: 'Politics',
      impact: ArticleImpact.high,
      whyItMatters: const ['Applies across upcoming state polls.'],
      insight: const EventInsight(
        what: 'Bill passed by voice vote',
        why: 'Modernizes electoral roll updates',
        people: [EventInsightPerson(name: 'Law Minister', role: 'actor')],
      ),
      sources: const [
        NewsArticleSource(
          id: 'a1',
          name: 'PIB',
          url: 'https://pib.gov.in/PressReleasePage.aspx?PRID=1',
          title: 'Official press release on electoral reform bill',
        ),
        NewsArticleSource(
          id: 'a2',
          name: 'The Hindu',
          url: 'https://www.thehindu.com/news/national/example',
          title: 'Parliament clears electoral reform legislation',
        ),
        NewsArticleSource(
          id: 'a3',
          name: 'LiveMint',
          url: 'https://www.livemint.com/politics/example',
          title: 'What the new electoral reform bill changes for voters',
        ),
        NewsArticleSource(
          id: 'a4',
          name: 'Amar Ujala',
          url: 'https://www.amarujala.com/lucknow/example',
          title: 'UP voters react to new election roll rules',
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    DataSaverStorage.debugReset();
    await DataSaverStorage.init();
    FeatureFlags.debugReset();
    StoryFollows.follows.value = {};
    Analytics.debugReset();
  });

  tearDown(() {
    Analytics.debugReset();
    FeatureFlags.debugReset();
    DataSaverStorage.debugReset();
  });

  group('Platform config & parity invariants', () {
    test('AndroidManifest registers pulse & summary links, disables backup, enables predictive back', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(manifest, contains('android:scheme="civix" android:host="pulse"'));
      expect(
        manifest,
        contains('android:scheme="civix" android:host="summary"'),
      );
      expect(manifest, contains('android:allowBackup="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      expect(manifest, contains('android:enableOnBackInvokedCallback="true"'));
    });

    test('iOS Info.plist removes release localhost ATS exception and PrivacyInfo declares CoarseLocation', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, isNot(contains('NSExceptionAllowsInsecureHTTPLoads')));
      expect(plist, contains('local news'));

      final privacy = File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync();
      expect(privacy, contains('NSPrivacyCollectedDataTypeCoarseLocation'));
    });

    test('firebase.json matches active in.civix.app Android appId', () {
      final json = File('firebase.json').readAsStringSync();
      expect(json, contains('1:122269484141:android:725faf8053bd714655ab64'));
      expect(
        json,
        isNot(contains('1:122269484141:android:6ada0c168485cfec55ab64')),
      );
    });
  });

  group('Reliability, telemetry & Data Saver', () {
    test('ApiClient carries a non-null default timeout', () {
      const client = ApiClient();
      expect(client.timeout, ApiClient.defaultTimeout);
      expect(client.timeout, const Duration(seconds: 25));
    });

    test('ErrorReporter logs sanitized error type without PII', () {
      final sink = _Sink();
      Analytics.debugSink = sink;
      ErrorReporter.report(
        const FormatException('sensitive payload'),
        null,
        source: 'unit_test',
      );
      expect(sink.events.length, 1);
      expect(sink.events.first.$1, 'app_error');
      expect(sink.events.first.$2, <String, Object>{
        'source': 'unit_test',
        'type': 'FormatException',
      });
    });

    test('DataSaverStorage persists preference and switches NewsArticle.preferredImageUrl', () async {
      final article = _sampleArticle();
      expect(article.preferredImageUrl, 'https://cdn.example.com/full.jpg');

      await DataSaverStorage.setEnabled(true);
      expect(DataSaverStorage.isEnabled, isTrue);
      expect(article.preferredImageUrl, 'https://cdn.example.com/thumb.jpg');

      DataSaverStorage.debugReset();
      await DataSaverStorage.init();
      expect(DataSaverStorage.isEnabled, isTrue);
    });

    test('OfflineFeedCache round-trips articles and ReelBloc falls back when offline', () async {
      FeatureFlags.current.value = const FeatureFlags(offlineFeed: true);
      final article = _sampleArticle();
      await OfflineFeedCache.save(FeedTab.forYou, [article]);

      final loaded = await OfflineFeedCache.load(FeedTab.forYou);
      expect(loaded, isNotNull);
      expect(loaded!.items.length, 1);
      expect(loaded.items.first.id, article.id);
      expect(loaded.items.first.sources.length, 4);
      expect(loaded.items.first.insight?.what, 'Bill passed by voice vote');

      final bloc = ReelBloc(_FailingNewsRepo(), _NoopInteractions());
      addTearDown(bloc.close);
      final settled = await bloc.stream.firstWhere((ReelState s) => !s.loading);
      expect(settled.loadFailed, isFalse);
      expect(settled.cards.length, 1);
      expect(settled.cards.first.id, article.id);
      expect(settled.interactionError, contains('Offline'));
    });
  });

  group('Remote FeatureFlags', () {
    test('loads flags from /api/AppConfig/features and reveals modules in ExplorePage', () async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'manifestoTracker': true,
            'governmentSchemes': true,
            'politicalFunding': false,
          }),
          200,
        ),
      );
      FeatureFlags.client = ApiClient(transport: mock);
      await FeatureFlags.load();
      expect(FeatureFlags.current.value.manifestoTracker, isTrue);
      expect(FeatureFlags.current.value.governmentSchemes, isTrue);
      expect(FeatureFlags.current.value.politicalFunding, isFalse);
    });

    testWidgets('ExplorePage hides modules by default and shows them when flags enable', (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const ExplorePage()),
      );
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
      expect(find.text('Manifesto tracker'), findsNothing);
      expect(find.text('Government schemes'), findsNothing);

      FeatureFlags.current.value = const FeatureFlags(
        manifestoTracker: true,
        governmentSchemes: true,
      );
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Government schemes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Manifesto tracker'), findsOneWidget);
      expect(find.text('Government schemes'), findsOneWidget);
    });
  });

  group('Multi-source coverage comparison', () {
    test('classifies official, national, business, and regional publishers factually', () {
      final sources = _sampleArticle().sources;
      expect(classifySourceKind(sources[0]), SourceKind.official);
      expect(classifySourceKind(sources[1]), SourceKind.national);
      expect(classifySourceKind(sources[2]), SourceKind.business);
      expect(classifySourceKind(sources[3]), SourceKind.regional);
    });

    testWidgets('SourceComparisonSheet renders source spread chips and side-by-side headlines', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: SourceComparisonSheet(article: _sampleArticle())),
        ),
      );
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
      expect(find.text('Compare coverage'), findsOneWidget);
      expect(find.text('Official & public · 1'), findsOneWidget);
      expect(find.text('National & wire · 1'), findsOneWidget);
      expect(
        find.text('Official press release on electoral reform bill'),
        findsOneWidget,
      );
      expect(
        find.text('Parliament clears electoral reform legislation'),
        findsOneWidget,
      );
    });
  });

  group('Official Voter Readiness Sheet', () {
    testWidgets('renders official ECI resources and accepted photo IDs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: VoterReadinessSheet(
              stateName: 'Uttar Pradesh',
              expectedDate: 'Feb 2027',
            ),
          ),
        ),
      );
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
      expect(find.text('Voter checklist'), findsOneWidget);
      expect(find.text('Uttar Pradesh · Feb 2027'), findsOneWidget);
      expect(find.text('Check your name on the electoral roll'), findsOneWidget);
      expect(find.text('ECI Voter Services Portal (ECINET)'), findsOneWidget);
      expect(find.text('Voter ID Card (EPIC / e-EPIC)'), findsOneWidget);
    });
  });

  group('Side-by-side Candidate Comparison', () {
    testWidgets('renders declared records and distinguishes missing data from zero', (tester) async {
      const first = CandidateDetail(
        id: 1,
        personId: 10,
        personName: 'Asha Verma',
        partyCode: 'INC',
        partyName: 'Indian National Congress',
        electionId: 100,
        electionName: 'Lok Sabha 2024',
        electionYear: 2024,
        electionType: 'LokSabha',
        constituencyId: 50,
        constituencyName: 'Lucknow',
        result: 'Won',
        isWinner: true,
        votesReceived: 512000,
        voteSharePercent: 48.5,
        marginVotes: 42000,
        ageAtNomination: 46,
        highestEducation: 'Post Graduate',
        totalAssets: 25000000,
        totalLiabilities: 1500000,
        netWorth: 23500000,
        criminalCaseCount: 0,
        seriousCriminalCaseCount: 0,
      );
      const second = CandidateDetail(
        id: 2,
        personId: 20,
        personName: 'Ramesh Rao',
        partyCode: 'BJP',
        partyName: 'Bharatiya Janata Party',
        electionId: 100,
        electionName: 'Lok Sabha 2024',
        electionYear: 2024,
        electionType: 'LokSabha',
        constituencyId: 50,
        constituencyName: 'Lucknow',
        result: 'Lost',
        votesReceived: 470000,
        voteSharePercent: 44.5,
        highestEducation: 'Graduate',
        totalAssets: 85000000,
        criminalCaseCount: null,
        seriousCriminalCaseCount: null,
      );

      final repo = CandidateRepository(const ApiClient());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CandidateComparePage(
            first: first,
            initialSecond: second,
            repository: repo,
          ),
        ),
      );
      expect(find.text('Compare candidates'), findsOneWidget);
      expect(find.text('Asha Verma'), findsOneWidget);
      expect(find.text('Ramesh Rao'), findsOneWidget);
      expect(find.text('₹2.5 Cr'), findsOneWidget);
      expect(find.text('₹8.5 Cr'), findsOneWidget);
      // Missing affidavit fields must display "Not recorded", never "0".
      expect(find.text('Not recorded'), findsWidgets);
    });
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/widgets/back_icon.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/candidates/data/repositories/candidate_repository.dart';
import 'package:in_election/features/candidates/domain/entities/candidate_detail.dart';
import 'package:in_election/features/candidates/presentation/pages/candidate_detail_page.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';
import 'package:in_election/features/feedback/data/feedback_repository.dart';
import 'package:in_election/features/feedback/presentation/pages/feedback_page.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    show NewsArticle;
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';
import 'package:in_election/features/news/presentation/pages/saved_articles_page.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
import 'package:in_election/features/news/presentation/pages/saved_story_pager_page.dart';
import 'package:in_election/features/news/presentation/pages/article_web_page.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_bottom_nav.dart';
import 'package:in_election/features/pulse/presentation/pulse_page.dart';
import 'package:in_election/features/settings/presentation/pages/you_page.dart';

NewsArticle saved(String id) => NewsArticle(
  id: id,
  title: 'Saved story $id',
  summary: 'What happened in $id.',
  source: 'Example source',
  url: 'https://example.com/$id',
  category: 'General',
  publishedAt: DateTime.now().toUtc(),
);

class SavedList extends NewsInteractionRepository {
  SavedList() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => const InteractionState();
  @override
  Future<List<NewsArticle>> getSaved() async => [saved('one'), saved('two')];
  @override
  Future<List<NewsArticle>> getLiked() async => [];
}

/// The feed no longer holds these stories, so the reader keeps the snapshot.
class AgedOut extends NewsRepository {
  AgedOut() : super(client: const ApiClient());
  @override
  Future<NewsArticle> getArticle(String articleId) async =>
      throw const ApiException(404, '');
}

class FakeFeedback extends FeedbackRepository {
  FakeFeedback({this.email = 'hello@example.com', this.fail = false})
    : super(const ApiClient());
  final String? email;
  final bool fail;
  final sent = <(FeedbackKind, String, String?)>[];

  @override
  Future<void> send({
    required FeedbackKind kind,
    required String message,
    String? contactEmail,
  }) async {
    if (fail) throw const ApiException(500, '');
    sent.add((kind, message, contactEmail));
  }

  @override
  Future<AppContact> contact() async => AppContact(email: email);
}

class Candidate extends CandidateRepository {
  Candidate() : super(const ApiClient());

  /// A candidate as the live API returns one: with an itemised financial
  /// declaration, which is what the "Detailed amounts" section needs.
  @override
  Future<CandidateDetail> getCandidate(int id) async =>
      CandidateDetail.fromJson(
        jsonDecode('''
{"id": 20509, "personId": 183, "personName": "Example Candidate",
 "electionName": "Assembly Election 2026", "electionYear": 2026,
 "electionType": "Assembly", "constituencyName": "Example", "result": "Won",
 "criminalCaseCount": 1, "totalAssets": 68799900.0,
 "totalLiabilities": 1988330.0, "netWorth": 66811570.0,
 "financials": {"currency": "INR", "totalAssets": 68799900.0,
   "totalLiabilities": 1988330.0, "netWorth": 66811570.0,
   "assets": [], "liabilities": []},
 "criminalCases": [{"id": 1, "status": "PendingTrial",
   "courtName": "Example court", "charges": []}]}
''')
            as Map<String, dynamic>,
      );
}

Widget page(Widget child, {ReelBloc? bloc}) => BlocProvider(
  create: (_) => bloc ?? ReelBloc(NewsRepository(), SavedList()),
  child: MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'preferences_offered': true,
    });
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
  });

  group('Declarations', () {
    testWidgets('open for a candidate with an itemised declaration', (
      tester,
    ) async {
      await tester.pumpWidget(
        page(CandidateDetailPage(candidateId: 1, repository: Candidate())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Declarations'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Detailed amounts'), findsOneWidget);
      await tester.tap(find.text('Detailed amounts'));
      await tester.pumpAndSettle();
      expect(find.text('Total liabilities'), findsOneWidget);
      // Scrolling the tab saves its offset; coming back to it must not read
      // that offset back as the tile's open state.
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Declarations'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Saved', () {
    testWidgets('a saved story opens in the app, and swipes to the next', (
      tester,
    ) async {
      await TokenStorage.save('signed-in');
      await tester.pumpWidget(
        page(
          SavedArticlesPage(
            kind: ArticleListKind.saved,
            repository: SavedList(),
            newsRepository: AgedOut(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved story one'));
      await tester.pumpAndSettle();
      expect(find.byType(SavedStoryPagerPage), findsOneWidget);
      expect(find.byType(ArticleWebPage), findsNothing);
      expect(find.text('Saved story one'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Saved story two'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Feedback & contact', () {
    testWidgets('sends a message, and lists the address to write to', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final feedback = FakeFeedback();
      await tester.pumpWidget(page(FeedbackPage(repository: feedback)));
      await tester.pumpAndSettle();
      expect(find.text('hello@example.com'), findsOneWidget);

      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Write a few words first.'), findsOneWidget);
      expect(feedback.sent, isEmpty);

      await tester.tap(find.text('Report a problem'));
      await tester.enterText(
        find.byKey(FeedbackPage.messageKey),
        'The map is blank.',
      );
      await tester.enterText(find.byKey(FeedbackPage.emailKey), 'not-email');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(feedback.sent, isEmpty);

      await tester.enterText(
        find.byKey(FeedbackPage.emailKey),
        'reader@example.com',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(feedback.sent, [
        (FeedbackKind.problem, 'The map is blank.', 'reader@example.com'),
      ]);
      expect(find.text('Thanks — we’ve got it'), findsOneWidget);
    });

    testWidgets('a failed send keeps the message to try again', (tester) async {
      final feedback = FakeFeedback(email: null, fail: true);
      await tester.pumpWidget(page(FeedbackPage(repository: feedback)));
      await tester.pumpAndSettle();
      expect(find.text('Email us'), findsNothing);
      await tester.enterText(find.byKey(FeedbackPage.messageKey), 'Hello');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.textContaining('couldn’t be sent'), findsOneWidget);
      expect(find.text('Hello'), findsOneWidget);
    });
  });

  group('Bottom menu', () {
    testWidgets('is on every page, and tabs replace rather than stack', (
      tester,
    ) async {
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      expect(find.byType(ReelBottomNav), findsOneWidget);

      await tester.tap(find.text('Elections'));
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.byType(ReelBottomNav), findsOneWidget);

      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      expect(find.byType(YouPage), findsOneWidget);
      expect(find.byType(ReelBottomNav), findsOneWidget);

      // Back from a tab is the feed, not the tab before it.
      InElectionApp.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsNothing);
      expect(find.byType(NewsFeedPage), findsOneWidget);

      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      expect(find.byType(YouPage), findsOneWidget);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(YouPage), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the middle button opens the summary; Saved is not a tab', (
      tester,
    ) async {
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ReelBottomNav),
          matching: find.text('Saved'),
        ),
        findsNothing,
      );
      expect(find.byType(ReelSummaryButton), findsOneWidget);
      await tester.tap(find.byType(ReelSummaryButton));
      await tester.pumpAndSettle();
      expect(find.byType(NewsSummaryPage), findsOneWidget);
      // The menu and its button stay, as on the menu's other pages.
      expect(find.byType(ReelBottomNav), findsOneWidget);
      expect(find.byType(ReelSummaryButton), findsOneWidget);
    });

    testWidgets('tab pages have no Back button and open without a slide', (
      tester,
    ) async {
      await tester.pumpWidget(const InElectionApp());
      await tester.pumpAndSettle();

      for (final (tab, type) in [
        ('Elections', ExplorePage),
        ('Pulse', PulsePage),
        ('You', YouPage),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(ReelBottomNav),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(type), findsOneWidget, reason: tab);
        // Opened in place, not slid in over the page before it.
        final route = ModalRoute.of(tester.element(find.byType(type)))!;
        expect(route.transitionDuration, Duration.zero, reason: tab);
        expect(find.byTooltip('Back'), findsNothing, reason: tab);
        expect(find.byType(BackIcon), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  });
}

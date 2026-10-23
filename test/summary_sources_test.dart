import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/article_web_page.dart';
import 'package:in_election/features/news/presentation/widgets/sourced_article_view.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

/// One day: an event two outlets reported, and one only one did.
class _OneDay extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [
      {
        'kind': kind.name,
        'start': '2026-10-01',
        'end': '2026-10-01',
        'overview': 'The day in brief.',
        'events': [
          {
            'rank': 1,
            'eventId': 'e1',
            'headline': 'Court issues directions',
            'summary': 'What the summary says.',
            'date': '2026-10-01',
            'source': 'NDTV',
            'url': 'https://ndtv.example/court',
            'sourceCount': 2,
            'whyItMatters': ['Sets the next hearing date', ' '],
            'sources': [
              {
                'id': 'a1',
                'source': 'NDTV',
                'url': 'https://ndtv.example/court',
                'title': 'Court issues directions',
              },
              {
                'id': 'a2',
                'source': 'The Hindu',
                'url': 'https://hindu.example/court',
                'title': 'Bench seeks clarifications',
              },
            ],
          },
          {
            'rank': 2,
            'eventId': 'e2',
            'headline': 'Poll schedule announced',
            'summary': 'One outlet only.',
            'date': '2026-10-01',
            'source': 'PTI',
            'url': 'https://pti.example/poll',
            'sources': [
              {'id': 'b1', 'source': 'PTI', 'url': 'https://pti.example/poll'},
            ],
          },
        ],
      },
    ],
  });
}

/// Hands back the other outlet's report, without the network.
class _Reports extends NewsRepository {
  final asked = <String>[];

  @override
  Future<NewsArticle> getArticle(String articleId) async {
    asked.add(articleId);
    return NewsArticle.fromJson({
      'id': articleId,
      'title': 'Bench seeks clarifications',
      'summary': 'What The Hindu says.',
      'source': 'The Hindu',
      'url': 'https://hindu.example/court',
    });
  }
}

/// Tells the test which routes are pushed, once it asks.
class _Pushes extends NavigatorObserver {
  void Function(Route<dynamic>)? onPush;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      onPush?.call(route);
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'an event lists its outlets, and a tap opens that outlet’s page',
    (tester) async {
      tester.view.physicalSize = const Size(400, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final reports = _Reports();
      final observer = _Pushes();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          navigatorObservers: [observer],
          home: NewsSummaryPage(repository: _OneDay(), newsRepository: reports),
        ),
      );
      await tester.pumpAndSettle();
      // "View all" beside the stories heading opens the day's first event.
      await tester.tap(find.textContaining('View all'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      // Outside the app's own frame there is nowhere to keep a like or a save,
      // so only sharing is offered.
      expect(find.byTooltip('Share'), findsOneWidget);
      expect(find.byTooltip('Like'), findsNothing);
      // No "Read more": the story itself is the way to the publisher.
      expect(find.text('Read more'), findsNothing);
      // Whose report it is, under the headline, with how long ago.
      expect(find.textContaining(RegExp(r'^NDTV · ')), findsOneWidget);
      // Why it matters, where the event says; blank points are dropped.
      expect(find.text('Why it matters'), findsOneWidget);
      expect(find.text('Sets the next hearing date'), findsOneWidget);
      // Two outlets reported it, so both are offered.
      expect(find.byType(SourceSwitcher), findsOneWidget);
      expect(find.byTooltip('NDTV'), findsOneWidget);
      expect(find.byTooltip('The Hindu'), findsOneWidget);

      expect(find.text('Sources'), findsOneWidget);

      // A tap on an outlet's mark opens that outlet's own page in the app's
      // reader, and the story on screen stays the summary's. The reader is a
      // web view, which a widget test cannot build, so the route pushed for it
      // is what is checked.
      final pushed = <Route<dynamic>>[];
      observer.onPush = pushed.add;
      await tester.tap(find.byTooltip('The Hindu'));
      await tester.pump();
      tester.takeException(); // the web view, with no platform to run on
      expect(pushed, hasLength(1));
      final other =
          (pushed.single as MaterialPageRoute).builder(
                tester.element(find.byType(NewsSummaryPage)),
              )
              as ArticleWebPage;
      expect(other.url, 'https://hindu.example/court');
      expect(other.source, 'The Hindu');
      expect(reports.asked, isEmpty);
      expect(find.text('What the summary says.'), findsOneWidget);
      pushed.clear();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      // Tapping the story opens the publisher in the app's reader. The reader
      // is a web view, which a widget test cannot build, so the route pushed
      // for it is what is checked.
      await tester.tap(find.text('What the summary says.'));
      await tester.pump();
      tester.takeException(); // the web view, with no platform to run on
      expect(pushed, hasLength(1));
      final reader =
          (pushed.single as MaterialPageRoute).builder(
                tester.element(find.byType(NewsSummaryPage)),
              )
              as ArticleWebPage;
      expect(reader.url, 'https://ndtv.example/court');
      expect(reader.source, 'NDTV');
    },
  );

  testWidgets('inside the app an event can be liked, saved and shared', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ReelBloc(
          NewsRepository(),
          NewsInteractionRepository(const ApiClient()),
        ),
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: NewsSummaryPage(
            repository: _OneDay(),
            newsRepository: _Reports(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // "View all" beside the stories heading opens the day's first event.
    await tester.tap(find.textContaining('View all'));
    await tester.pumpAndSettle();
    for (final label in ['Like', 'Dislike', 'Save', 'Share']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('an event one outlet reported shows no row of outlets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(
          repository: _OneDay(),
          newsRepository: _Reports(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // "View all" beside the stories heading opens the day's first event.
    await tester.tap(find.textContaining('View all'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.text('Court issues directions'),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.byType(SourceSwitcher), findsNothing);
    // And no "Why it matters" where the event gives none.
    expect(find.text('Why it matters'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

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
import 'package:in_election/features/news/presentation/widgets/sourced_article_view.dart';
import 'package:in_election/features/news/presentation/pages/article_web_page.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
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
          // The cover is the first story; the slides begin with the second.
          {
            'rank': 1,
            'eventId': 'e0',
            'headline': 'Opening story',
            'summary': 'The cover.',
            'date': '2026-10-01',
            'source': 'PTI',
            'url': 'https://pti.example/opening',
          },
          {
            'rank': 2,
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
            'rank': 3,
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
    'a story offers sharing and its reason, and "Read source" opens it in full',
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
          builder: (context, child) => MediaQuery(
            // The feed's bulb breathes for as long as it is on screen, which a
            // test that waits for the page to settle would wait on for ever.
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          navigatorObservers: [observer],
          home: NewsSummaryPage(repository: _OneDay(), newsRepository: reports),
        ),
      );
      await tester.pumpAndSettle();
      // A swipe from the cover reaches the second story's slide.
      await tester.drag(find.text('Opening story'), const Offset(-300, 0));
      await tester.pumpAndSettle();

      // Outside the app's own frame there is nowhere to keep a like or a save,
      // so only sharing is offered.
      expect(find.byTooltip('Share'), findsOneWidget);
      expect(find.byTooltip('Like'), findsNothing);
      // Comments need only the story's own id, not the app's record of likes.
      expect(find.byKey(ImmersiveArticleView.commentButtonKey), findsOneWidget);
      // Whose report it is, under the headline, with how long ago.
      expect(find.textContaining(RegExp(r'^NDTV · ')), findsOneWidget);
      // The outlets and "Read more" are not shown on the story itself.
      expect(find.byType(SourceSwitcher), findsNothing);
      expect(find.text('Sources'), findsNothing);
      expect(find.text('Read more'), findsNothing);
      // Why it matters, where the event says; blank points are dropped.
      expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsOneWidget);
      expect(find.text('Sets the next hearing date.'), findsOneWidget);
      expect(find.text('What the summary says.'), findsOneWidget);

      // "Read source" opens the story's publisher in the app's reader. The reader
      // is a web view, which a widget test cannot build, so the route pushed
      // for it is what is checked.
      final pushed = <Route<dynamic>>[];
      observer.onPush = pushed.add;
      await tester.tap(find.text('Read source'));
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
          builder: (context, child) => MediaQuery(
            // The feed's bulb breathes for as long as it is on screen, which a
            // test that waits for the page to settle would wait on for ever.
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: NewsSummaryPage(
            repository: _OneDay(),
            newsRepository: _Reports(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // A swipe from the cover reaches the second story's slide.
    await tester.drag(find.text('Opening story'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    for (final label in ['Like', 'Dislike', 'Save', 'Share']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    expect(find.byKey(ImmersiveArticleView.commentButtonKey), findsOneWidget);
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
        builder: (context, child) => MediaQuery(
          // The feed's bulb breathes for as long as it is on screen, which a
          // test that waits for the page to settle would wait on for ever.
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: NewsSummaryPage(
          repository: _OneDay(),
          newsRepository: _Reports(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.text('Opening story'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.drag(
      find.text('Court issues directions'),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Poll schedule announced'), findsOneWidget);
    expect(find.byType(SourceSwitcher), findsNothing);
    // And no "Why it matters" where the event gives none.
    expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

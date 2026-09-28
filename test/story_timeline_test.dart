import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/article_page.dart';
import 'package:in_election/features/news/presentation/pages/article_web_page.dart';
import 'package:in_election/features/news/presentation/pages/story_pager_page.dart';
import 'package:in_election/features/news/presentation/widgets/source_avatars.dart';
import 'package:in_election/features/news/presentation/widgets/sourced_article_view.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';

const theHindu = NewsArticleSource(
  id: 'a',
  name: 'The Hindu',
  url: 'https://www.thehindu.com/news/one',
);

/// Three accounts of one event — the same development, reported differently,
/// which the reader can switch between from the bottom of the story.
const sources = [
  NewsArticleSource(
    id: 'a',
    name: 'The Hindu',
    url: 'https://www.thehindu.com/news/one',
    title: 'Contractors paid, corporation confirms',
  ),
  NewsArticleSource(
    id: 'b',
    name: 'NDTV',
    url: 'https://ndtv.com/news/two',
    title: 'Dues cleared, say officials, as protest enters second month',
  ),
  NewsArticleSource(
    id: 'c',
    name: 'Times of India',
    url: 'https://timesofindia.indiatimes.com/three',
    title: 'Payment order issued for stalled civic works',
  ),
];

const event = NewsArticle(
  // The promoted report is itself one of the event's named sources, which is
  // how the API attributes coverage: its id is The Hindu's.
  id: 'a',
  title: 'Contractors paid after a month of protests',
  summary: 'What happened.',
  source: 'The Hindu',
  url: 'https://www.thehindu.com/news/one',
  category: 'City',
  sources: sources,
);

/// Nothing else reported this one, so the entry falls back to its own publisher.
const loneEvent = NewsArticle(
  id: 'lone',
  title: 'A development only one outlet carried',
  summary: '',
  source: 'Deccan Herald',
  url: 'https://deccanherald.com/only',
  category: 'City',
);

/// The developments either side of [event] in its chronology.
final earlierStill = NewsArticle(
  id: 'earlier',
  title: 'The contractors down tools',
  summary: '',
  source: 'Deccan Herald',
  url: 'https://deccanherald.com/earlier',
  category: 'City',
  incidentId: 'incident',
  publishedAt: DateTime.utc(2026, 9, 10),
);

/// NDTV's account of the same development, as the app holds it — which the
/// source mark knows only by id until it is fetched.
final ndtvReport = NewsArticle(
  id: 'b',
  title: 'Dues cleared, say officials, as protest enters second month',
  summary: 'NDTV on the same development.',
  source: 'NDTV',
  url: 'https://ndtv.com/news/two',
  category: 'City',
  incidentId: 'incident',
  publishedAt: DateTime.utc(2026, 9, 12),
);

class FakeArticles extends NewsRepository {
  final Map<String, NewsArticle> byId;
  int calls = 0;
  FakeArticles(this.byId) : super(client: const ApiClient());

  @override
  Future<NewsArticle> getArticle(String articleId) async {
    calls++;
    return byId[articleId]!;
  }
}

Future<void> pump(WidgetTester tester, Widget child) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.pumpWidget(
    // The app's article view reads likes and saves off the reel bloc, so the
    // routes these sheets open need it above the navigator, as the app has it.
    BlocProvider(
      create: (_) => ReelBloc(
        NewsRepository(),
        NewsInteractionRepository(const ApiClient()),
      ),
      child: MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens a development the way a chronology row does.
///
/// [inChronology] is what the sheet passes when it knows the developments
/// around this one; without it the article has nowhere to be opened but on its
/// own.
Future<void> openEvent(
  WidgetTester tester,
  NewsArticle article, {
  List<NewsArticle>? inChronology,
  NewsRepository? repository,
}) async {
  await pump(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => openEventStory(
          context,
          article,
          chronology: inChronology,
          incidentId: inChronology == null ? null : 'incident',
          repository: repository,
        ),
        child: const Text('open'),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('A publisher keeps the same mark wherever it appears', (
    tester,
  ) async {
    // Colour is derived from the name, so an outlet doesn't change appearance
    // between two events in the same chronology.
    await pump(tester, const SourceAvatars(sources: sources));
    expect(find.text('3 sources'), findsOneWidget);
    // One mark per publisher, each falling back to its initial until its own
    // favicon arrives.
    expect(find.text('T'), findsNWidgets(2));
    expect(find.text('N'), findsOneWidget);
  });

  testWidgets('A single publisher is counted in the singular', (tester) async {
    await pump(tester, const SourceAvatars(sources: [theHindu]));
    expect(find.text('1 source'), findsOneWidget);
  });

  testWidgets('Past four publishers the rest become a count', (tester) async {
    final many = [
      for (var i = 0; i < 9; i++)
        NewsArticleSource(
          id: '$i',
          name: 'Outlet $i',
          url: 'https://outlet$i.example/story',
        ),
    ];
    await pump(tester, SourceAvatars(sources: many));
    expect(find.text('9 sources'), findsOneWidget);
    // A row of nine circles stops being a glance and starts being a list.
    expect(find.text('O'), findsNWidgets(4));
  });

  testWidgets('The count is dropped where a name already says who it is', (
    tester,
  ) async {
    await pump(
      tester,
      const SourceAvatars(sources: [theHindu], showCount: false),
    );
    expect(find.text('1 source'), findsNothing);
  });

  testWidgets('A development opens straight onto the story, with every '
      'outlet along the bottom', (tester) async {
    await openEvent(
      tester,
      event,
      inChronology: [event, earlierStill],
      repository: FakeArticles({}),
    );
    // No panel asking which outlet to read first.
    expect(find.textContaining('Reported by'), findsNothing);
    expect(find.byType(StoryPagerPage), findsOneWidget);
    expect(find.text(event.title), findsOneWidget);
    // One square mark per outlet, each named for the reader and for a screen
    // reader.
    expect(find.byKey(SourceSwitcher.key_), findsOneWidget);
    for (final source in sources) {
      expect(find.byTooltip(source.name), findsOneWidget);
    }
  });

  testWidgets('An event nobody else covered has nothing to switch between', (
    tester,
  ) async {
    await openEvent(tester, loneEvent);
    expect(find.byType(ArticlePage), findsOneWidget);
    expect(find.text(loneEvent.title), findsOneWidget);
    expect(find.byKey(SourceSwitcher.key_), findsNothing);
  });

  testWidgets('A source mark loads that outlet’s report in place', (
    tester,
  ) async {
    final repository = FakeArticles({'b': ndtvReport});
    await openEvent(
      tester,
      event,
      inChronology: [event, earlierStill],
      repository: repository,
    );
    await tester.tap(find.byTooltip('NDTV'));
    await tester.pumpAndSettle();
    expect(repository.calls, 1, reason: 'the mark knows the report by id only');
    // Still the same place in the story: the development before it is a swipe
    // away, and the reader never left for the publisher's site.
    expect(find.byType(StoryPagerPage), findsOneWidget);
    expect(find.byType(ArticleWebPage), findsNothing);
    expect(find.text(ndtvReport.title), findsOneWidget);
    expect(find.text(event.title), findsNothing);
    expect(find.text(earlierStill.title), findsOneWidget);

    // Back to the first outlet: already held, so nothing is fetched again.
    await tester.tap(find.byTooltip('The Hindu'));
    await tester.pumpAndSettle();
    expect(repository.calls, 1);
    expect(find.text(event.title), findsOneWidget);
  });

  testWidgets('The promoted report opens without being fetched again', (
    tester,
  ) async {
    // The first outlet's report is the development the chronology already
    // handed over.
    final repository = FakeArticles({});
    await openEvent(
      tester,
      event,
      inChronology: [event, earlierStill],
      repository: repository,
    );
    expect(repository.calls, 0);
    expect(find.text(event.title), findsOneWidget);
  });

  testWidgets(
    'Where the first outlet is another report, it is the one opened',
    (tester) async {
      final ndtvFirst = NewsArticle(
        id: 'a',
        title: 'Contractors paid after a month of protests',
        summary: 'What happened.',
        source: 'The Hindu',
        url: 'https://www.thehindu.com/news/one',
        category: 'City',
        sources: [sources[1], sources[0], sources[2]],
      );
      final repository = FakeArticles({'b': ndtvReport});
      await openEvent(tester, ndtvFirst, repository: repository);
      expect(find.byType(ArticlePage), findsOneWidget);
      expect(repository.calls, 1);
      expect(find.text(ndtvReport.title), findsOneWidget);
    },
  );

  testWidgets('A development opens the app’s own story, not the publisher’s '
      'site', (tester) async {
    await openEvent(tester, event, repository: FakeArticles({}));
    expect(find.byType(ArticlePage), findsOneWidget);
    expect(find.byType(ArticleWebPage), findsNothing);
    expect(find.text(event.title), findsOneWidget);
  });
}

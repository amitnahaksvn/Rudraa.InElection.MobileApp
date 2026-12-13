import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';

/// The time a reader sees is the publisher's, and how much room a development
/// gets in a chronology follows from the event's impact.
///
/// The two travel together on every feed row, so they are covered together.

NewsArticle entry({
  required String id,
  required String title,
  required ArticleImpact impact,
  DateTime? eventDate,
}) => NewsArticle(
  id: id,
  title: title,
  summary: '',
  source: 'Example source',
  url: 'https://example.com/$id',
  category: 'City',
  impact: impact,
  eventDate: eventDate ?? DateTime.utc(2026, 9, 13, 12),
  incidentId: 'incident',
);

class FakeTimeline extends NewsRepository {
  final List<NewsArticle> items;
  FakeTimeline(this.items) : super(client: const ApiClient());

  @override
  Future<StoryTimeline> getTimeline(
    String incidentId, {
    String? before,
  }) async =>
      StoryTimeline(description: 'What has happened so far', items: items);
}

/// Pads a chronology out past the length at which thinning begins, with
/// developments that carry a story rather than crowd it.
///
/// The folding and the smaller rows are for long stories; a test that means to
/// exercise them has to hand the sheet one.
List<NewsArticle> longStory(List<NewsArticle> items) => [
  ...items,
  for (var index = items.length; index < 12; index++)
    entry(
      id: 'earlier-$index',
      title: 'An earlier ruling, number $index',
      impact: ArticleImpact.high,
    ),
];

/// Opens the sheet the way the article view does, so the test exercises the
/// real route rather than a widget lifted out of it.
Future<void> openTimeline(
  WidgetTester tester,
  List<NewsArticle> items, {
  NewsArticle? from,
}) async {
  final article = from ?? items.first;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showStoryTimeline(
                context,
                article,
                repository: FakeTimeline(items),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

double titleSize(WidgetTester tester, String title) =>
    tester.widget<Text>(find.text(title)).style!.fontSize!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('The time shown is the publisher’s', () {
    test(
      'the publisher’s timestamp wins over the event’s and the crawler’s',
      () {
        // Ingestion writes roughly half of all events with a date but no clock,
        // stored as midnight UTC, so an event date is often not a time at all.
        // The article carries the real one, and the feed orders a day by it.
        final article = NewsArticle(
          id: 'a',
          title: 'A development',
          summary: '',
          source: 'Example source',
          url: 'https://example.com/a',
          category: 'City',
          eventDate: DateTime.utc(2026, 9, 13),
          publishedAt: DateTime.utc(2026, 9, 13, 21, 40),
          crawledAt: DateTime.utc(2026, 9, 14, 2, 5),
        );
        expect(article.displayTime, DateTime.utc(2026, 9, 13, 21, 40));
      },
    );

    test(
      'a report filed without a time falls back rather than showing none',
      () {
        NewsArticle withDates({
          DateTime? published,
          DateTime? event,
          DateTime? crawled,
        }) => NewsArticle(
          id: 'a',
          title: 'A development',
          summary: '',
          source: 'Example source',
          url: 'https://example.com/a',
          category: 'City',
          eventDate: event,
          publishedAt: published,
          crawledAt: crawled,
        );
        final published = DateTime.utc(2026, 9, 13, 21, 40);
        final happened = DateTime.utc(2026, 9, 13, 17, 13);
        final crawled = DateTime.utc(2026, 9, 14, 2, 5);
        expect(
          withDates(
            published: published,
            event: happened,
            crawled: crawled,
          ).displayTime,
          published,
        );
        expect(
          withDates(event: happened, crawled: crawled).displayTime,
          happened,
        );
        expect(withDates(crawled: crawled).displayTime, crawled);
        expect(withDates().displayTime, isNull);
      },
    );

    test('the feed payload carries both times and the impact through', () {
      final article = NewsArticle.fromJson(const {
        'id': 'a',
        'title': 'A development',
        'summary': '',
        'source': 'Example source',
        'url': 'https://example.com/a',
        'category': 'City',
        'eventDate': '2026-09-13T17:13:00Z',
        'publishedAt': '2026-09-13T21:40:00Z',
        'impact': 'High',
      });
      expect(article.eventDate, DateTime.utc(2026, 9, 13, 17, 13));
      expect(article.displayTime, article.publishedAt);
      expect(article.impact, ArticleImpact.high);
    });
  });

  group('Impact bands', () {
    test('the four bands rank, and the stray fifth rides with Critical', () {
      expect(ArticleImpact.parse('Critical'), ArticleImpact.critical);
      expect(ArticleImpact.parse('High'), ArticleImpact.high);
      expect(ArticleImpact.parse('Medium'), ArticleImpact.medium);
      expect(ArticleImpact.parse('Low'), ArticleImpact.low);
      // Still written on a handful of records by the ingestion pipeline.
      expect(ArticleImpact.parse('Breaking'), ArticleImpact.critical);
      expect(ArticleImpact.parse(' high '), ArticleImpact.high);
      expect(ArticleImpact.parse('HIGH'), ArticleImpact.high);
    });

    test(
      'a band this build has never heard of is not mistaken for a real one',
      () {
        expect(ArticleImpact.parse(null), ArticleImpact.unknown);
        expect(ArticleImpact.parse(''), ArticleImpact.unknown);
        expect(ArticleImpact.parse('Moderate'), ArticleImpact.unknown);
        expect(ArticleImpact.unknown.isMajor, isFalse);
        expect(ArticleImpact.critical.isMajor, isTrue);
        expect(ArticleImpact.high.isMajor, isTrue);
        expect(ArticleImpact.medium.isMajor, isFalse);
      },
    );
  });

  group('The chronology gives each development room by impact', () {
    // Only once it is long enough to need to: see the short-story tests below.
    final major = entry(
      id: 'major',
      title: 'The ruling lands',
      impact: ArticleImpact.high,
    );
    final middling = entry(
      id: 'middling',
      title: 'A minister responds',
      impact: ArticleImpact.medium,
    );
    final minorOne = entry(
      id: 'minor-one',
      title: 'A spokesman confirms the date',
      impact: ArticleImpact.low,
    );
    final minorTwo = entry(
      id: 'minor-two',
      title: 'A local body notes the order',
      impact: ArticleImpact.low,
    );

    testWidgets('a run of low developments folds into its count', (
      tester,
    ) async {
      await openTimeline(
        tester,
        longStory([major, middling, minorOne, minorTwo]),
      );
      expect(find.text('2 more events'), findsOneWidget);
      // Folded, not dropped — but not spending a row each either.
      expect(find.text(minorOne.title), findsNothing);
      expect(find.text(minorTwo.title), findsNothing);
      // The developments that carry the story keep their rows.
      expect(find.text(major.title), findsOneWidget);
      expect(find.text(middling.title), findsOneWidget);
    });

    testWidgets('opening the count shows what it was hiding', (tester) async {
      await openTimeline(
        tester,
        longStory([major, middling, minorOne, minorTwo]),
      );
      await tester.tap(find.text('2 more events'));
      await tester.pumpAndSettle();
      expect(find.text(minorOne.title), findsOneWidget);
      expect(find.text(minorTwo.title), findsOneWidget);
    });

    testWidgets('one folded development is counted in the singular', (
      tester,
    ) async {
      await openTimeline(tester, longStory([major, minorOne]));
      expect(find.text('1 more event'), findsOneWidget);
    });

    testWidgets('a medium development is set smaller than a high one', (
      tester,
    ) async {
      await openTimeline(
        tester,
        longStory([major, middling, minorOne, minorTwo]),
      );
      expect(
        titleSize(tester, middling.title),
        lessThan(titleSize(tester, major.title)),
        reason:
            'the eye should run past the middling entries to the ones that matter',
      );
    });

    testWidgets('the reader’s own place in the story is never folded away', (
      tester,
    ) async {
      // Arriving from a low-impact development and finding it hidden would
      // leave the reader unable to see where they are.
      await openTimeline(
        tester,
        longStory([major, middling, minorOne, minorTwo]),
        from: minorTwo,
      );
      expect(find.text('2 more events'), findsNothing);
      expect(find.text(minorTwo.title), findsOneWidget);
      expect(find.textContaining('You’re here'), findsOneWidget);
    });

    testWidgets('a short story is left alone, whatever its impacts', (
      tester,
    ) async {
      // Four developments crowd nothing, so none of them is folded away and
      // none is set smaller than the others. The grading still arrives on
      // every row; it simply has no work to do here.
      await openTimeline(tester, [major, middling, minorOne, minorTwo]);
      expect(find.textContaining('more event'), findsNothing);
      expect(find.text(minorOne.title), findsOneWidget);
      expect(find.text(minorTwo.title), findsOneWidget);
      expect(titleSize(tester, middling.title), titleSize(tester, major.title));
      expect(titleSize(tester, minorOne.title), titleSize(tester, major.title));
    });

    // The minor development leads in both of these, so the assertion is about
    // the threshold rather than about how far down the sheet a row happens to
    // sit — and the reader arrives from the one below it, since their own
    // place in a story is never folded away.
    List<NewsArticle> story(int length) => [
      minorOne,
      for (var index = 1; index < length; index++)
        entry(
          id: 'ruling-$index',
          title: 'A ruling, number $index',
          impact: ArticleImpact.high,
        ),
    ];

    testWidgets('ten developments is still a short story', (tester) async {
      final ten = story(10);
      await openTimeline(tester, ten, from: ten[1]);
      expect(find.text(minorOne.title), findsOneWidget);
      expect(find.textContaining('more event'), findsNothing);
    });

    testWidgets('eleven is where the folding starts', (tester) async {
      final eleven = story(11);
      await openTimeline(tester, eleven, from: eleven[1]);
      expect(find.textContaining('1 more event'), findsOneWidget);
      expect(find.text(minorOne.title), findsNothing);
    });

    testWidgets('an ungraded development stays visible rather than folding', (
      tester,
    ) async {
      final ungraded = entry(
        id: 'ungraded',
        title: 'Something the pipeline has not graded',
        impact: ArticleImpact.unknown,
      );
      await openTimeline(tester, longStory([major, ungraded]));
      expect(find.text(ungraded.title), findsOneWidget);
      expect(find.textContaining('more event'), findsNothing);
    });
  });
}

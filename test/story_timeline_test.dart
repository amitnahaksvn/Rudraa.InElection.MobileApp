import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/source_avatars.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';

const theHindu = NewsArticleSource(
  id: 'a',
  name: 'The Hindu',
  url: 'https://www.thehindu.com/news/one',
);

const sources = [
  NewsArticleSource(
    id: 'a',
    name: 'The Hindu',
    url: 'https://www.thehindu.com/news/one',
  ),
  NewsArticleSource(
    id: 'b',
    name: 'NDTV',
    url: 'https://ndtv.com/news/two',
  ),
  NewsArticleSource(
    id: 'c',
    name: 'Times of India',
    url: 'https://timesofindia.indiatimes.com/three',
  ),
];

const event = NewsArticle(
  id: 'event',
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

Future<void> pump(WidgetTester tester, Widget child) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );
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

  testWidgets('An event names every outlet that reported it', (tester) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showEventSources(context, event),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text(event.title), findsOneWidget);
    expect(find.text('Reported by 3 sources'), findsOneWidget);
    for (final source in sources) {
      expect(find.text(source.name), findsOneWidget);
    }
    // The domain, so the reader can see where a tap is about to take them —
    // and without the `www.` that tells them nothing.
    expect(find.text('thehindu.com'), findsOneWidget);
    expect(find.text('ndtv.com'), findsOneWidget);
  });

  testWidgets('An event nobody else covered still names its own publisher', (
    tester,
  ) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showEventSources(context, loneEvent),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Reported by 1 source'), findsOneWidget);
    expect(find.text('Deccan Herald'), findsOneWidget);
  });
}

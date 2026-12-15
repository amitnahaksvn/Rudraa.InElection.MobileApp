import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/news_search_page.dart';

NewsArticle _story(String id, String title) => NewsArticle(
  id: id,
  title: title,
  summary: '',
  source: 'Example source',
  url: 'https://example.com/$id',
  category: 'News',
  newsFeed: true,
);

/// Answers searches from a fixed archive, recording each query it is asked.
class _Archive extends NewsRepository {
  final queries = <(String, String?)>[];
  bool fail = false;
  bool paged = false;
  bool empty = false;
  _Archive() : super(client: const ApiClient());

  @override
  Future<NewsFeedPage> search(
    String query, {
    String? before,
    int limit = 20,
  }) async {
    queries.add((query, before));
    if (fail) throw Exception('offline');
    if (empty) return const NewsFeedPage(items: [], nextCursor: null);
    if (paged) {
      final start = before == null ? 0 : int.parse(before);
      return NewsFeedPage(
        items: [
          for (var i = start; i < start + 20; i++)
            _story('s$i', 'Kejriwal story number $i'),
        ],
        nextCursor: start == 0 ? '20' : null,
      );
    }
    return NewsFeedPage(
      items: [_story('archived', 'Archive story about Kejriwal')],
      nextCursor: null,
    );
  }
}

Widget _page(_Archive archive) => MaterialApp(
  home: NewsSearchPage(
    articles: [_story('loaded', 'Loaded story about Kejriwal')],
    colors: AppColorScheme.light,
    repository: archive,
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Loaded stories match at once, then the archive replaces them '
      'after a pause in typing', (tester) async {
    final archive = _Archive();
    await tester.pumpWidget(_page(archive));

    await tester.enterText(find.byType(TextField), 'k');
    await tester.enterText(find.byType(TextField), 'kejri');
    await tester.pump();
    expect(find.text('Loaded story about Kejriwal'), findsOneWidget);
    expect(archive.queries, isEmpty, reason: 'waits for typing to pause');

    await tester.pump(NewsSearchPage.debounce);
    await tester.pump();
    expect(archive.queries, [
      ('kejri', null),
    ], reason: 'one request, not one per keystroke');
    expect(find.text('Archive story about Kejriwal'), findsOneWidget);
    expect(find.text('Loaded story about Kejriwal'), findsNothing);
  });

  testWidgets('When search fails the loaded matches stay on screen', (
    tester,
  ) async {
    final archive = _Archive()..fail = true;
    await tester.pumpWidget(_page(archive));

    await tester.enterText(find.byType(TextField), 'kejriwal');
    await tester.pump(NewsSearchPage.debounce);
    await tester.pump();
    expect(find.text('Loaded story about Kejriwal'), findsOneWidget);
  });

  testWidgets('A single character is not sent to the server', (tester) async {
    final archive = _Archive();
    await tester.pumpWidget(_page(archive));

    await tester.enterText(find.byType(TextField), 'k');
    await tester.pump(NewsSearchPage.debounce * 2);
    expect(archive.queries, isEmpty);
  });

  testWidgets('Scrolling to the end of the results loads the next page', (
    tester,
  ) async {
    final archive = _Archive()..paged = true;
    await tester.pumpWidget(_page(archive));

    await tester.enterText(find.byType(TextField), 'kejriwal');
    await tester.pump(NewsSearchPage.debounce);
    await tester.pump();
    expect(find.text('Kejriwal story number 0'), findsOneWidget);
    // Drag up until the next page has loaded and its rows are reachable.
    for (var i = 0; i < 20 && archive.queries.length < 2; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump();
    }
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Kejriwal story number 25'),
      300,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(archive.queries, [('kejriwal', null), ('kejriwal', '20')]);
    expect(find.text('Kejriwal story number 25'), findsOneWidget);
  });

  testWidgets('The start page invites a search and offers no made-up terms', (
    tester,
  ) async {
    await tester.pumpWidget(_page(_Archive()));
    await tester.pump();

    expect(find.text('Search for what matters'), findsOneWidget);
    expect(
      find.text('Try searching for'),
      findsNothing,
      reason: 'one story gives too few terms to suggest',
    );
  });

  testWidgets('A search nothing matches shows the no-results page', (
    tester,
  ) async {
    final archive = _Archive()..empty = true;
    await tester.pumpWidget(_page(archive));

    await tester.enterText(find.byType(TextField), 'zzzzqq');
    await tester.pump(NewsSearchPage.debounce);
    await tester.pump();

    expect(find.text('No results found'), findsOneWidget);
    expect(find.textContaining('zzzzqq'), findsWidgets);
    expect(find.text('Search tips'), findsOneWidget);
  });

  for (final scheme in [AppColorScheme.light, AppColorScheme.dark]) {
    testWidgets('Results and the failure page draw without errors in '
        '${scheme == AppColorScheme.dark ? 'night' : 'day'} colours', (
      tester,
    ) async {
      final archive = _Archive()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: NewsSearchPage(
            articles: [_story('loaded', 'Loaded story about Kejriwal')],
            colors: scheme,
            repository: archive,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'kejri');
      await tester.pump(NewsSearchPage.debounce);
      await tester.pump();
      expect(find.text('Loaded story about Kejriwal'), findsOneWidget);
      expect(find.textContaining('1 article'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzzzqq');
      await tester.pump(NewsSearchPage.debounce);
      await tester.pump();
      expect(find.text('Search is unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

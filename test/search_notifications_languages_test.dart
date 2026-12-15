// Search and the notifications page in every language the app offers: each
// label is worded in all six, and the pages lay out without overflowing in the
// fonts Hindi, Telugu, Odia and Bengali are really drawn in.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/localization/app_strings.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/news_search_page.dart';
import 'package:in_election/features/notifications/data/notification_inbox.dart';
import 'package:in_election/features/notifications/presentation/notification_inbox_page.dart';

import 'support/indic.dart';

const _codes = ['hi', 'te', 'or', 'kn', 'ta', 'bn'];

/// The English labels a page passes to tr()/trf(), read from its source.
Set<String> _labels(String path) {
  final pattern = RegExp(
    r"""\btrf?\(\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")""",
  );
  return {
    for (final m in pattern.allMatches(File(path).readAsStringSync()))
      (m.group(1) ?? m.group(2)!).replaceAll(r"\'", "'"),
  };
}

NewsArticle _story(String id, String title) => NewsArticle(
  id: id,
  title: title,
  summary: '',
  source: 'Example source',
  url: 'https://example.com/$id',
  category: 'News',
  newsFeed: true,
);

class _Archive extends NewsRepository {
  bool empty = false;
  _Archive() : super(client: const ApiClient());

  @override
  Future<NewsFeedPage> search(
    String query, {
    String? before,
    int limit = 20,
  }) async => NewsFeedPage(
    items: empty ? const [] : [_story('a', 'चुनाव आयोग की बैठक')],
    nextCursor: null,
  );
}

Future<void> _use(WidgetTester tester, String code) async {
  await tester.runAsync(() async {
    await useLanguage(code);
    await loadFonts();
  });
  AppLocalizations.current = AppLocalizations(Locale(code));
  addTearDown(
    () => AppLocalizations.current = const AppLocalizations(Locale('en')),
  );
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('Every search and notification label is worded in all six languages', () {
    final labels = {
      ..._labels('lib/features/news/presentation/pages/news_search_page.dart'),
      ..._labels(
        'lib/features/notifications/presentation/notification_inbox_page.dart',
      ),
      // Named in tables and read through tr() when drawn.
      'All', 'Following', 'Summaries', 'Elections', 'Politics', 'Parliament',
      'Policy', 'Courts', 'Economy', 'World', 'Defence', 'Sports',
      'Technology',
    };
    expect(labels.length, greaterThan(30));
    // Kannada, Tamil and Bengali are worded by the API for most labels; the
    // app carries the ones the API has not got.
    const notOnTheApi = {
      'Politics',
      'World',
      'Defence',
      'Sports',
      'Technology',
      'Summaries',
      'Notifications',
      'Show older',
      'Story update',
      'Top story',
      'Week ending',
      'Could not load your notifications.',
      'No notifications in the last 30 days.',
      'Turn on alerts in You > Settings, or follow a story, and the alerts you get will be kept here.',
      'Search for what matters',
      'Search tips',
      'Best match',
      'No results found',
      'Did you mean:',
      'Try something else',
    };
    for (final code in _codes) {
      final table = kTranslations[code]!;
      final shipped = code == 'hi' || code == 'te' || code == 'or';
      final missing = labels
          .where(
            (l) =>
                (shipped || notOnTheApi.contains(l)) && !table.containsKey(l),
          )
          .toList();
      expect(missing, isEmpty, reason: '$code is missing $missing');
    }
  });

  for (final code in ['hi', 'te', 'or', 'bn']) {
    group('Search in $code', () {
      Widget page(_Archive archive, {List<NewsArticle>? articles}) =>
          MaterialApp(
            key: UniqueKey(),
            theme: withIndicFallback(ThemeData.light()),
            home: NewsSearchPage(
              key: UniqueKey(),
              articles: articles ?? [_story('loaded', 'चुनाव आयोग की बैठक')],
              colors: AppColorScheme.light,
              repository: archive,
            ),
          );

      testWidgets('the start page', (tester) async {
        await _use(tester, code);
        await tester.pumpWidget(page(_Archive()));
        await tester.pump();
        expect(
          find.text(kTranslations[code]!['Search for what matters']!),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('no results, with a "did you mean" for a slip of the pen', (
        tester,
      ) async {
        await _use(tester, code);
        await tester.pumpWidget(page(_Archive()..empty = true));
        // One letter off a word the loaded story uses (Devanagari, so the
        // words must not be cut at their vowel signs).
        await tester.enterText(find.byType(TextField), 'चुनाब');
        await tester.pump(NewsSearchPage.debounce);
        await tester.pump();
        expect(
          find.text(kTranslations[code]!['No results found']!),
          findsOneWidget,
        );
        expect(find.text('चुनाव'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('results', (tester) async {
        await _use(tester, code);
        await tester.pumpWidget(page(_Archive()));
        await tester.enterText(find.byType(TextField), 'चुनाव');
        await tester.pump(NewsSearchPage.debounce);
        await tester.pump();
        expect(find.text('चुनाव आयोग की बैठक'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    });

    group('Notifications in $code', () {
      testWidgets('lists, filters and the empty message', (tester) async {
        await _use(tester, code);
        InboxItem item(int id, InboxKind kind, String title, {String? story}) =>
            InboxItem.fromJson({
              'id': id,
              'kind': kind.name,
              'sentAt': DateTime.now().toUtc().toIso8601String(),
              'title': title,
              'link': 'civix://article/6b08394ffb542287b376be28',
              'storyName': ?story,
            });
        await tester.pumpWidget(
          MaterialApp(
            theme: withIndicFallback(ThemeData.light()),
            home: NotificationInboxPage(
              load: ({String? before}) async => InboxPage([
                item(2, InboxKind.top, 'नई बड़ी ख़बर'),
                item(1, InboxKind.story, 'एक घटनाक्रम', story: 'लंबी कहानी'),
              ], null),
              open: (_) {},
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.text(kTranslations[code]!['Notifications']!),
          findsOneWidget,
        );
        // Bengali's 'Today' comes from the API, not from the app.
        if (kTranslations[code]!.containsKey('Today')) {
          expect(find.text(kTranslations[code]!['Today']!), findsOneWidget);
          expect(find.text('Today'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      });
    });
  }
}

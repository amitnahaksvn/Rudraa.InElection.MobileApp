import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

Map<String, dynamic> _event(
  int rank,
  String headline, {
  List<String> related = const [],
}) => {
  'rank': rank,
  'eventId': 'e$rank',
  'headline': headline,
  'summary': 'What happened.',
  'date': '2026-10-20',
  'source': 'NDTV',
  'url': 'https://ndtv.example/$rank',
  'related': [
    for (final (i, r) in related.indexed)
      {
        'eventId': 'r$rank$i',
        'headline': r,
        'summary': '',
        'date': '2026-10-20',
        'source': 'PTI',
        'url': 'https://pti.example/$rank/$i',
      },
  ],
};

/// A day whose overview names its stories, as the API writes it: not in the
/// events' order, a long headline cut short and closed with a full stop, and
/// one line naming a related report rather than the event's own headline.
Map<String, dynamic> _day() => {
  'kind': 'day',
  'start': '2026-10-20',
  'end': '2026-10-20',
  'overview':
      'India-New Zealand Free Trade Agreement Officially Enters Into Effect | '
      'West Bengal Government Orders Safety Review of Kolkata Pandals After. | '
      'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur | '
      'A story the day did not carry',
  'events': [
    _event(
      1,
      'RSS Chief Mohan Bhagwat Urges Government To Act',
      related: [
        'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur',
      ],
    ),
    _event(
      2,
      'West Bengal Government Orders Safety Review of Kolkata Pandals After '
      'Stampede',
    ),
    _event(
      3,
      'India-New Zealand Free Trade Agreement Officially Enters Into Effect',
    ),
  ],
};

class _Summaries extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [_day()],
  });
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  final period = SummaryPage.fromJson({
    'items': [_day()],
  }).items.single;

  test('An overview line finds the story it names', () {
    expect(
      period.eventForOverviewLine(
        'India-New Zealand Free Trade Agreement Officially Enters Into Effect',
      ),
      2,
    );
    // Cut short, and closed with a full stop the headline doesn't have.
    expect(
      period.eventForOverviewLine(
        'West Bengal Government Orders Safety Review of Kolkata Pandals After.',
      ),
      1,
    );
    // A related report's headline leads to the event it belongs to.
    expect(
      period.eventForOverviewLine(
        'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur',
      ),
      0,
    );
    expect(period.eventForOverviewLine('A story the day did not carry'), null);
    // Too little left to tell one story from another.
    expect(period.eventForOverviewLine('India.'), null);
  });

  testWidgets('A tap on an overview line opens the story it names', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _Summaries()),
      ),
    );
    await tester.pumpAndSettle();
    // The lines that name a story are links, and say so.
    expect(find.bySemanticsLabel(RegExp('^Open story: ')), findsNWidgets(3));
    expect(find.textContaining('did not carry'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Open story: A story the day did not carry.'),
      findsNothing,
    );

    await tester.tap(find.textContaining('Free Trade Agreement').first);
    await tester.pumpAndSettle();
    // The third of the day's three stories.
    expect(find.text('3 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"View all" says how many stories it opens, and opens them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _Summaries()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('View all 3'), findsOneWidget);
    await tester.tap(find.text('View all 3'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
  });
}

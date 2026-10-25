import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

/// One day with two events, with or without the API's category breakdown.
class _OneDay extends NewsSummaryRepository {
  final bool breakdown;
  final String overview;
  _OneDay({required this.breakdown, this.overview = 'The day in brief.'});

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
        'overview': overview,
        'stats': {
          'keyEvents': 2,
          'leaders': 5,
          'developing': 1,
          'storiesAnalysed': 791,
        },
        if (breakdown)
          'categoryBreakdown': [
            {'category': 'Judiciary', 'count': 3},
            {'category': 'Elections', 'count': 2},
            {'category': 'States', 'count': 1},
            {'category': 'Other', 'count': 4},
          ],
        'events': [
          {
            'rank': 1,
            'eventId': 'e1',
            'headline': 'Court issues directions',
            'summary': 'What happened.',
            'date': '2026-10-01',
            'source': 'NDTV',
            'url': '',
            'tags': ['Courts'],
            if (breakdown) 'category': 'Judiciary',
          },
          {
            'rank': 2,
            'eventId': 'e2',
            'headline': 'Poll schedule announced',
            'summary': 'What happened next.',
            'date': '2026-10-01',
            'source': 'PTI',
            'url': '',
            'tags': ['Elections'],
            if (breakdown) 'category': 'Other',
          },
        ],
      },
    ],
  });
}

/// A day that arrives only when [arrive] completes.
class _Slow extends _OneDay {
  final Future<void> arrive;
  _Slow(this.arrive) : super(breakdown: true);

  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async {
    await arrive;
    return super.getPage(kind, before: before, limit: limit);
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> open(WidgetTester tester, {required bool breakdown}) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _OneDay(breakdown: breakdown)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Whether each segment along the top is lit.
  List<bool> lit(WidgetTester tester) => tester
      .widgetList<Container>(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_StorySegments',
          ),
          matching: find.byType(Container),
        ),
      )
      .map((c) => (c.decoration as BoxDecoration).color == Colors.white)
      .toList();

  testWidgets(
    'the cover leads with the top story, and a swipe reaches the next',
    (tester) async {
      await open(tester, breakdown: true);
      expect(find.text('Court issues directions'), findsOneWidget);
      expect(find.text('What happened.'), findsOneWidget);
      // A segment for each of the day's two stories, and no category tiles or
      // overview in their place.
      expect(find.text('The day in brief.'), findsNothing);
      expect(find.text('Key events'), findsNothing);
      expect(find.text('791'), findsNothing);

      // The cover leads with its story's category; the next story, a swipe
      // away, leads with its category too...
      expect(find.text('Judiciary'), findsOneWidget);
      expect(lit(tester), [true, false]);
      // ...or with its first tag where the category is only "Other".
      await tester.drag(
        find.text('Court issues directions'),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Poll schedule announced'), findsOneWidget);
      expect(find.text('Elections'), findsOneWidget);
      // The segments along the top follow: the second story's is lit too.
      expect(lit(tester), [true, true]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the cover\'s category chip opens that category\'s stories', (
    tester,
  ) async {
    await open(tester, breakdown: true);
    await tester.tap(find.text('Judiciary'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryEventsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching to weekly keeps the day on screen, then fades over', (
    tester,
  ) async {
    await open(tester, breakdown: true);
    // Both titles are "<name> Highlights"; only a week's name carries its
    // dates.
    final dayTitleLine = find.text('Highlights');
    final weekTitle = find.textContaining(RegExp(r'Week.* · '));
    expect(dayTitleLine, findsOneWidget);
    expect(weekTitle, findsNothing);
    await tester.tap(find.text('Weekly'));
    // Part-way through: the day is still there, with the week arriving.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(dayTitleLine, findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpAndSettle();
    expect(weekTitle, findsOneWidget);
    expect(dayTitleLine, findsOneWidget);

    // And back again.
    await tester.tap(find.text('Daily'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('a day is named by how long ago it was', () {
    final now = DateTime(2026, 10, 3, 9); // a Saturday
    String title(int y, int m, int d) => dayTitle(DateTime(y, m, d), now: now);
    expect(title(2026, 10, 3), 'Today');
    expect(title(2026, 10, 2), 'Yesterday');
    expect(title(2026, 10, 1), 'Last Thursday');
    expect(title(2026, 9, 28), 'Last Monday');
    // Seven days back is still named by its day...
    expect(title(2026, 9, 26), 'Last Saturday');
    // ...and anything older by its date.
    expect(title(2026, 9, 25), '25 September');
    expect(title(2025, 12, 31), '31 December');
  });

  test('the day turns over at midnight', () {
    // 3:44 on Sunday morning is already Sunday: Saturday is yesterday.
    final earlyMorning = DateTime(2026, 10, 4, 3, 44);
    expect(dayTitle(DateTime(2026, 10, 4), now: earlyMorning), 'Today');
    expect(dayTitle(DateTime(2026, 10, 3), now: earlyMorning), 'Yesterday');
    expect(dayTitle(DateTime(2026, 10, 2), now: earlyMorning), 'Last Friday');
    // One minute before midnight it is still Saturday.
    final lastMinute = DateTime(2026, 10, 3, 23, 59);
    expect(dayTitle(DateTime(2026, 10, 3), now: lastMinute), 'Today');
    expect(dayTitle(DateTime(2026, 10, 2), now: lastMinute), 'Yesterday');
  });

  testWidgets('the title names the day', (tester) async {
    await open(tester, breakdown: true);
    // The fixture's day, 1 October 2026, named for whenever this runs.
    final name = dayTitle(DateTime(2026, 10, 1));
    expect(find.text(name), findsOneWidget);
    expect(find.text('Highlights'), findsOneWidget);
  });

  testWidgets('while it loads the page is the story layout in bare shapes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final arrive = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _Slow(arrive.future)),
      ),
    );
    await tester.pump();
    // The switch where the story page has it, and no spinner: the old page.
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_StoryLoading',
      ),
      findsOneWidget,
    );
    arrive.complete();
    await tester.pumpAndSettle();
    expect(find.text('Court issues directions'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_StoryLoading',
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a breakdown the category chip opens nothing', (
    tester,
  ) async {
    await open(tester, breakdown: false);
    expect(find.text('Courts'), findsOneWidget);
    await tester.tap(find.text('Courts'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryEventsPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

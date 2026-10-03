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

  testWidgets('the four figures are the API\'s category breakdown', (
    tester,
  ) async {
    await open(tester, breakdown: true);
    for (final label in ['Judiciary', 'Elections', 'States', 'Other']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.bySemanticsLabel('3 Judiciary'), findsOneWidget);
    expect(find.bySemanticsLabel('4 Other'), findsOneWidget);
    // Not the headline figures they replace.
    expect(find.text('Key events'), findsNothing);
    expect(find.text('791'), findsNothing);

    // An event leads with its category...
    await tester.tap(find.textContaining('’s 2 highlights'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('JUDICIARY'), findsOneWidget);
    // ...and with its first tag where the category is only "Other".
    await tester.drag(
      find.text('Court issues directions'),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('ELECTIONS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching to weekly keeps the day on screen, then fades over', (
    tester,
  ) async {
    await open(tester, breakdown: true);
    // Both titles break after the name; only a week's name carries its dates.
    final dayTitleLine = find.textContaining('in Indian Politics');
    final weekTitle = find.textContaining(' · ');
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
    expect(find.text('Explore 2 major events'), findsOneWidget);

    // And back again.
    await tester.tap(find.text('Daily'));
    await tester.pumpAndSettle();
    expect(find.textContaining('’s 2 highlights'), findsOneWidget);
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

  test('the small hours still belong to the day before', () {
    // 1:23 on Saturday morning reads as Friday night.
    final night = DateTime(2026, 10, 3, 1, 23);
    expect(dayTitle(DateTime(2026, 10, 2), now: night), 'Today');
    expect(dayTitle(DateTime(2026, 10, 1), now: night), 'Yesterday');
    expect(dayTitle(DateTime(2026, 9, 30), now: night), 'Last Wednesday');
    // By five the day has turned.
    final morning = DateTime(2026, 10, 3, 5);
    expect(dayTitle(DateTime(2026, 10, 3), now: morning), 'Today');
    expect(dayTitle(DateTime(2026, 10, 2), now: morning), 'Yesterday');
    expect(dayTitle(DateTime(2026, 10, 1), now: morning), 'Last Thursday');
  });

  testWidgets('the stories heading and button name the day as the title does', (
    tester,
  ) async {
    await open(tester, breakdown: true);
    // The fixture's day, 1 October 2026, named for whenever this runs.
    final name = dayTitle(DateTime(2026, 10, 1));
    final dated = RegExp(r'^\d').hasMatch(name);
    expect(
      find.text(
        dated ? 'Top stories on $name' : 'Top stories ${name.toLowerCase()}',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Explore ${dated ? name : name.toLowerCase()}’s 2 highlights'),
      findsOneWidget,
    );
  });

  testWidgets('an overview listing stories shows each as a point, in full', (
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
          repository: _OneDay(
            breakdown: true,
            overview:
                'RSS intensifies outreach | Shivakumar protests over '
                'voter deletions |  | Court questions omission',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final point in [
      'RSS intensifies outreach',
      'Shivakumar protests over voter deletions',
      'Court questions omission',
    ]) {
      expect(find.text(point), findsOneWidget);
    }
    expect(find.textContaining('|'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a breakdown the headline figures stand in', (
    tester,
  ) async {
    await open(tester, breakdown: false);
    for (final label in ['Key events', 'Leaders', 'Developing', 'Stories']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('791'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

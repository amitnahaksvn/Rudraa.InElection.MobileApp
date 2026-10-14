import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

/// A day with three Judiciary events and one Other, so a tap on the
/// Judiciary tile opens a multi-page CategoryEventsPage - the one page the
/// main _PeriodPager's cover page never exists on, which is exactly the gap
/// that let its progress dots fall out of step with the page actually on
/// screen.
class _ThreeJudiciary extends NewsSummaryRepository {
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
        'stats': {
          'keyEvents': 4,
          'leaders': 5,
          'developing': 1,
          'storiesAnalysed': 791,
        },
        'categoryBreakdown': [
          {'category': 'Judiciary', 'count': 3},
          {'category': 'Other', 'count': 1},
        ],
        'events': [
          for (final i in [1, 2, 3])
            {
              'rank': i,
              'eventId': 'j$i',
              'headline': 'Judiciary event $i',
              'summary': 'What happened $i.',
              'date': '2026-10-0$i',
              'source': 'NDTV',
              'url': '',
              'tags': const <String>[],
              'category': 'Judiciary',
            },
          {
            'rank': 4,
            'eventId': 'o1',
            'headline': 'Other event',
            'summary': 'Something else.',
            'date': '2026-10-04',
            'source': 'PTI',
            'url': '',
            'tags': const <String>[],
            'category': 'Other',
          },
        ],
      },
    ],
  });
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// Every dot `_Progress` drew, read off its `AnimatedContainer`s by size -
  /// 9 for the lit one, 7 for the rest (see `_Progress` in
  /// news_summary_page.dart). `_Progress` excludes itself from semantics, so
  /// reading pixel size is the only way to tell them apart from outside the
  /// file.
  List<double> dotWidths(WidgetTester tester) => tester
      .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
      .map((c) => (c.constraints!.maxWidth))
      .toList();

  testWidgets(
    'opening a category from its tile lights the first dot, not none of them',
    (tester) async {
      tester.view.physicalSize = const Size(400, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: NewsSummaryPage(repository: _ThreeJudiciary()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('3 Judiciary'));
      await tester.pumpAndSettle();

      // On CategoryEventsPage now, opened on the category's first event.
      expect(find.text('Judiciary event 1'), findsOneWidget);

      final widths = dotWidths(tester);
      expect(widths, hasLength(4)); // 3 Judiciary + 1 Other, category-first.
      // Exactly the first dot lit - not none (the bug: selected=0 matched no
      // 1-based dot at all) and not the second (the bug's other face: a
      // page's dot lighting one position behind where it actually is).
      expect(widths[0], 9.0);
      expect(widths.sublist(1), everyElement(7.0));
    },
  );

  testWidgets('swiping to the category\'s last event lights its own dot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _ThreeJudiciary()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('3 Judiciary'));
    await tester.pumpAndSettle();

    // Swipe through all 3 Judiciary events plus the 1 Other one: 3 swipes
    // lands on the 4th (last) page.
    for (var i = 0; i < 3; i++) {
      await tester.fling(
        find.byType(PageView),
        const Offset(-350, 0),
        1000,
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('Other event'), findsOneWidget);

    final widths = dotWidths(tester);
    expect(widths, hasLength(4));
    // Exactly the last (4th) dot lit - the bug left the 3rd lit instead,
    // one page behind the one actually on screen.
    expect(widths.sublist(0, 3), everyElement(7.0));
    expect(widths[3], 9.0);
  });
}

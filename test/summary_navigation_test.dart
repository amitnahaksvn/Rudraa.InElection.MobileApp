import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

/// One day with four events.
class _Day extends NewsSummaryRepository {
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
        'stats': {'keyEvents': 4},
        'events': [
          for (var rank = 1; rank <= 4; rank++)
            {
              'rank': rank,
              'eventId': 'e$rank',
              'headline': 'Headline number $rank',
              'summary': 'What happened, part $rank.',
              'date': '2026-10-01',
              'source': 'PTI',
              'url': '',
              'tags': ['Tag'],
            },
        ],
      },
    ],
  });
}

/// Two days, each with three events.
class _TwoDays extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [
      for (final day in ['2026-10-02', '2026-10-01'])
        {
          'kind': kind.name,
          'start': day,
          'end': day,
          'overview': 'The day in brief.',
          'stats': {'keyEvents': 3},
          'events': [
            for (var rank = 1; rank <= 3; rank++)
              {
                'rank': rank,
                'eventId': '$day-$rank',
                'headline': '$day story $rank',
                'summary': 'What happened.',
                'date': day,
                'source': 'PTI',
                'url': '',
                'tags': ['Tag'],
              },
          ],
        },
    ],
  });
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// Opens the summary over a home page, as the app's centre button does.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NewsSummaryPage(repository: _Day()),
                  ),
                ),
                child: const Text('Open summary'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open summary'));
    await tester.pumpAndSettle();
  }

  /// Whether the slide for [eventId] fills the screen.
  bool onScreen(WidgetTester tester, String eventId) {
    final slide = find.byKey(ValueKey(eventId));
    return slide.evaluate().isNotEmpty && tester.getRect(slide).left == 0;
  }

  testWidgets('A swipe from the cover shows the next story at once', (
    tester,
  ) async {
    await open(tester);
    await tester.drag(find.text('Headline number 1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(onScreen(tester, 'e2'), isTrue);
  });

  testWidgets('A tap cuts to the next story, with no slide', (tester) async {
    await open(tester);
    // On the right of the headline: past the left third, which goes back.
    await tester.tapAt(
      Offset(350, tester.getCenter(find.text('Headline number 1')).dy),
    );
    // One frame, no settling: a slide would still be under way here.
    await tester.pump();
    expect(onScreen(tester, 'e2'), isTrue);
    expect(find.byKey(const ValueKey('e1')), findsNothing);
  });

  testWidgets('A tap on the left third cuts back to the story before', (
    tester,
  ) async {
    await open(tester);
    final y = tester.getCenter(find.text('Headline number 1')).dy;
    await tester.tapAt(Offset(350, y));
    await tester.pump();
    await tester.tapAt(Offset(350, y));
    await tester.pump();
    expect(onScreen(tester, 'e3'), isTrue);

    await tester.tapAt(Offset(40, y));
    await tester.pump();
    expect(onScreen(tester, 'e2'), isTrue);
    await tester.tapAt(Offset(40, y));
    await tester.pump();
    expect(onScreen(tester, 'e1'), isTrue);
    // From the first story, back stays put.
    await tester.tapAt(Offset(40, y));
    await tester.pump();
    expect(onScreen(tester, 'e1'), isTrue);
  });

  testWidgets('Android back on a story returns to the cover, at once', (
    tester,
  ) async {
    await open(tester);
    await tester.drag(find.text('Headline number 1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(onScreen(tester, 'e2'), isTrue);

    // The system back button or gesture.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('e2')), findsNothing);
    expect(find.byType(NewsSummaryPage), findsOneWidget);
    expect(find.text('Open summary'), findsNothing);

    // On the cover, back leaves the summary as usual.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NewsSummaryPage), findsNothing);
    expect(find.text('Open summary'), findsOneWidget);
  });

  testWidgets('An up swipe changes the day from the last story, too', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NewsSummaryPage(repository: _TwoDays()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026-10-02 story 1'), findsOneWidget);

    // Across to the last story of the day.
    final across = find.byType(PageView).at(1);
    await tester.drag(across, const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.drag(across, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('2026-10-02 story 3'), findsOneWidget);

    // Up and down are still the way to the other day.
    await tester.fling(
      find.byType(PageView).first,
      const Offset(0, -400),
      1500,
    );
    await tester.pumpAndSettle();
    expect(find.text('2026-10-01 story 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

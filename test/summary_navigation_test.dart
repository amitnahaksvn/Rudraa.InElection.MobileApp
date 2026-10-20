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

  testWidgets('A tapped tile opens its story at once, with no scroll-through', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Headline number 2').first);
    // A single frame: an animated move would still be on its way.
    await tester.pump();
    expect(onScreen(tester, 'e2'), isTrue);
    // Nothing between the cover and the story slid past on the way.
    expect(find.byKey(const ValueKey('e1')), findsNothing);
  });

  testWidgets('Android back on a story returns to the cover, at once', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Headline number 2').first);
    await tester.pumpAndSettle();
    expect(onScreen(tester, 'e2'), isTrue);

    // The system back button or gesture.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('e2')), findsNothing);
    expect(find.byKey(const ValueKey('e1')), findsNothing);
    expect(find.byType(NewsSummaryPage), findsOneWidget);
    expect(find.text('Open summary'), findsNothing);

    // On the cover, back leaves the summary as usual.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NewsSummaryPage), findsNothing);
    expect(find.text('Open summary'), findsOneWidget);
  });
}

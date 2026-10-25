import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_backdrop.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
import 'package:in_election/features/summary/presentation/pages/summary_event_page.dart';

/// One week with one event, without the network.
class _OneWeek extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [
      {
        'kind': kind.name,
        'start': '2026-09-28',
        'end': '2026-10-04',
        'isComplete': false,
        'overview': 'The week in brief.',
        'stats': {
          'keyEvents': 1,
          'leaders': 0,
          'developing': 0,
          'storiesAnalysed': 10,
        },
        'events': [
          {
            'rank': 1,
            'eventId': 'e1',
            'headline': 'Winter session opens',
            'summary': 'What happened.',
            'date': '2026-09-29',
            'source': 'NDTV',
            'url': '',
            'tags': ['Parliament'],
          },
        ],
      },
    ],
  });
}

String _backdrop(WidgetTester tester) {
  final image = _backdropImage(tester).image;
  return (image as AssetImage).assetName;
}

DecorationImage _backdropImage(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).image != null,
        )
        // The innermost: the page's own, in front of the route's.
        .last,
  );
  return (box.decoration as BoxDecoration).image!;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('The summary follows the $mode theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: NewsSummaryPage(repository: _OneWeek()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        dark ? AppColors.bgDark : AppColors.bgLight,
      );
      expect(
        _backdrop(tester),
        dark ? kAppBackgroundAsset : kAppBackgroundLightAsset,
      );
      // Fainter than on other pages: the summary is dense with text.
      expect(
        _backdropImage(tester).opacity,
        dark ? AppBackdrop.quietDarkOpacity : AppBackdrop.quietLightOpacity,
      );
      // The cover's headline is read on the foot of the photograph, where it
      // fades into the theme's ground: white on the dark one, ink on the
      // light.
      final headline = tester.widget<Text>(find.text('Winter session opens'));
      expect(headline.style?.color, dark ? Colors.white : AppColors.inkLight);
      expect(tester.takeException(), isNull);
    });

    testWidgets('An event page follows the $mode theme', (tester) async {
      final period = (await _OneWeek().getPage(SummaryKind.week)).items.single;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: SummaryEventPage(period: period, event: period.events.single),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _backdrop(tester),
        dark ? kAppBackgroundAsset : kAppBackgroundLightAsset,
      );
      final headline = tester.widget<Text>(find.text('Winter session opens'));
      expect(
        headline.style?.color,
        dark ? AppColors.inkDark : AppColors.inkLight,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

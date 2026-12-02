import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/widgets/loading_photo.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
import 'package:in_election/features/summary/presentation/pages/summary_event_page.dart';

SummaryPage _page({String? thumbnailUrl}) => SummaryPage.fromJson({
  'items': [
    {
      'kind': 'day',
      'start': '2026-10-01',
      'end': '2026-10-01',
      'overview': 'The day in brief.',
      'stats': {'keyEvents': 1},
      'events': [
        {
          'rank': 1,
          'eventId': 'e1',
          'headline': 'High Court stays the new tax rule',
          'summary': 'The court paused the rule for a month.',
          'imageUrl': 'https://example.com/a.jpg',
          'thumbnailUrl': thumbnailUrl,
          'date': '2026-10-01',
          'source': 'PTI',
          'url': '',
          'tags': ['Courts'],
        },
      ],
    },
  ],
});

class _Repository extends NewsSummaryRepository {
  final String? thumbnailUrl;
  _Repository({this.thumbnailUrl});

  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => _page(thumbnailUrl: thumbnailUrl);
}

Future<void> _show(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(400, 880);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.dark(), home: page));
  // Not pumpAndSettle: the light sweeps for as long as the photo is awaited.
  await tester.pump();
  await tester.pump();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  const small = 'https://example.com/a-thumb.webp';

  test('A highlight keeps its small picture, also once saved or shared', () {
    final event = _page(thumbnailUrl: small).items.single.events.single;
    expect(event.thumbnailUrl, small);
    expect(event.toArticle().thumbnailUrl, small);
    expect(_page().items.single.events.single.thumbnailUrl, isNull);
  });

  testWidgets(
    'While a highlight photo loads, its small copy is shown blurred',
    (tester) async {
      await _show(
        tester,
        NewsSummaryPage(repository: _Repository(thumbnailUrl: small)),
      );

      expect(find.byKey(photoLoadingKey), findsOneWidget);
      expect(
        tester.widget<CachedNetworkImage>(find.byKey(photoPreviewKey)).imageUrl,
        small,
      );
    },
  );

  testWidgets('A highlight with no small copy loads under the light alone', (
    tester,
  ) async {
    await _show(tester, NewsSummaryPage(repository: _Repository()));

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    expect(find.byKey(photoPreviewKey), findsNothing);
  });

  testWidgets('A highlight opened on its own page loads the same way', (
    tester,
  ) async {
    final period = _page(thumbnailUrl: small).items.single;
    await _show(
      tester,
      SummaryEventPage(period: period, event: period.events.single),
    );

    final preview = tester.widget<CachedNetworkImage>(
      find.byKey(photoPreviewKey),
    );
    expect(preview.imageUrl, small);
    // Cut where the photograph will be, so it does not shift as it sharpens.
    expect(preview.alignment, const Alignment(0, -0.35));
  });
}

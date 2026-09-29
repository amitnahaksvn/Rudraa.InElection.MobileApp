import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/share_card.dart';

final _article = NewsArticle(
  id: '6a9dd2804d2ea5bc77f748d7',
  title: 'Three Ex-Maoists Form Unified Left Front in Telangana',
  summary:
      'Three former top CPI (Maoist) Central Committee members have announced '
      'plans to launch a united front of left-wing and Marxist-Leninist parties '
      'and minority organisations in Telangana.',
  source: 'DeccanHerald',
  url: 'https://example.com/story',
  category: 'News',
  publishedAt: DateTime.utc(2026, 9, 28, 20, 14),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('The share card renders to a phone-sized PNG', (tester) async {
    final png = await tester.runAsync(
      () => renderShareCard(_article, photoTimeout: Duration.zero),
    );

    expect(png, isNotNull);
    // PNG signature, then the IHDR chunk's width and height.
    expect(png!.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = ByteData.sublistView(png, 16, 24);
    expect(header.getUint32(0), 1080);
    expect(header.getUint32(4), 1920);
  });

  testWidgets('The card tells the story: source, headline, summary, app', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: ShareCard(article: _article)),
      ),
    );

    expect(find.text('DeccanHerald'), findsOneWidget);
    expect(find.text(_article.title), findsOneWidget);
    expect(find.text(_article.summary), findsOneWidget);
    expect(find.text('Read the full story on Civix'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

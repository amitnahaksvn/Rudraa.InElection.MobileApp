import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/share_card.dart';

import 'summary_samples.dart';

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

  group('A summary longer than the card has room for', () {
    NewsArticle story(String title, String summary) => NewsArticle(
      id: 'x',
      title: title,
      summary: summary,
      source: 'DeccanHerald',
      url: 'https://example.com/story',
      category: 'News',
      publishedAt: DateTime.utc(2026, 10, 24),
    );

    Future<void> show(WidgetTester tester, NewsArticle a) {
      // A surface the card's own size: in the default 800 x 600 it is squeezed
      // to 600 tall, and what is measured is not the card that is shared.
      tester.view.physicalSize = ShareCard.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ShareCard(article: a),
        ),
      );
    }

    double photoHeight(WidgetTester tester) =>
        tester.getSize(find.byType(Stack).first).height;

    /// Whether the summary as drawn is the whole of it: the text widget holds
    /// all the lines it needs in the room it was given, measured on its own
    /// here rather than from what the card planned.
    ({bool whole, bool fits, int? maxLines}) drawn(
      WidgetTester tester,
      String summary,
    ) {
      final widget = tester.widget<Text>(find.text(summary));
      final room = tester.getSize(find.text(summary));
      final painter = TextPainter(
        text: TextSpan(text: summary, style: widget.style),
        textDirection: TextDirection.ltr,
        maxLines: widget.maxLines,
      )..layout(maxWidth: room.width);
      final result = (
        whole: widget.maxLines == null,
        fits: painter.height <= room.height + 0.01,
        maxLines: widget.maxLines,
      );
      painter.dispose();
      return result;
    }

    testWidgets('a short one leaves the card as it was: 270 photo, 19 / 14', (
      tester,
    ) async {
      await show(tester, _article);

      expect(photoHeight(tester), 270);
      expect(
        tester.widget<Text>(find.text(_article.title)).style!.fontSize,
        19,
      );
      expect(
        tester.widget<Text>(find.text(_article.summary)).style!.fontSize,
        14,
      );
      expect(drawn(tester, _article.summary).whole, isTrue);
    });

    testWidgets('gives up photo before text, and shows the whole summary', (
      tester,
    ) async {
      // Grown a sentence at a time until the card first has to give up some
      // photo, so the test does not depend on how wide the test font is.
      const sentence = 'The state is considering daily work for labourers.';
      String? summary;
      for (var n = 1; n < 60 && summary == null; n++) {
        final candidate = List.filled(n, sentence).join(' ');
        await show(tester, story('Telangana plans a jobs scheme', candidate));
        if (photoHeight(tester) < 270) summary = candidate;
      }
      expect(summary, isNotNull);

      final photo = photoHeight(tester);
      expect(photo, lessThan(270));
      expect(photo, greaterThanOrEqualTo(150));
      // The photo goes first: the text is still at its full size, and whole.
      expect(tester.widget<Text>(find.text(summary!)).style!.fontSize, 14);
      final d = drawn(tester, summary);
      expect(d.whole, isTrue);
      expect(d.fits, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ends in an ellipsis, not a fade, when nothing fits', (
      tester,
    ) async {
      final summary = List.filled(
        30,
        'The state is considering daily work for labourers.',
      ).join(' ');
      await show(tester, story('Telangana plans a jobs scheme', summary));

      expect(photoHeight(tester), 150);
      final text = tester.widget<Text>(find.text(summary));
      expect(text.style!.fontSize, 12.5);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.maxLines, isNotNull);
      expect(drawn(tester, summary).fits, isTrue);
      expect(tester.takeException(), isNull);
    });

    for (final (name, title, summary) in [
      ('Hindi', hindiTitle, hindiSummary),
      ('Telugu', teluguTitle, teluguSummary),
      ('Odia', odiaTitle, odiaSummary),
    ]) {
      testWidgets('the longest $name summary is drawn inside the card', (
        tester,
      ) async {
        await show(tester, story(title, summary));

        final d = drawn(tester, summary);
        expect(d.fits, isTrue);
        final text = tester.getRect(find.text(summary));
        // Clear of the footer, whose row has 10 above it.
        final footer = tester.getRect(
          find.text('Read the full story on Civix'),
        );
        expect(text.bottom, lessThanOrEqualTo(footer.top - 10 + 0.01));
        final titleSize = tester
            .widget<Text>(find.text(title))
            .style!
            .fontSize!;
        expect(titleSize, inInclusiveRange(16, 19));
        expect(tester.takeException(), isNull);
      });
    }
  });
}

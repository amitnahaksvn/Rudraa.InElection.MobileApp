import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/ads/presentation/story_ad_badge.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

const _badge = ValueKey('badge');

const _short = 'A short summary of the story.';
const _long =
    'Kolkata Police imposed three-day restrictions in central Kolkata '
    'following a deadly pandal stampede. Rescue and investigation efforts '
    'continue as officials review crowd management at major pandals across '
    'the city ahead of the final days of the festival. Officials said the '
    'restrictions cover gatherings of five or more people near the site, and '
    'that shops in the area may open as usual while the inquiry goes on.';

NewsArticle _article(String summary, {bool points = false, int events = 0}) =>
    NewsArticle(
      id: 'badge',
      title: 'Kolkata Imposes Section 163 BNSS After Pandal Stampede Tragedy',
      summary: summary,
      source: 'IndiaDotCom',
      url: 'https://example.com/badge',
      category: 'News',
      tags: const ['Kolkatapolice'],
      incidentId: events > 0 ? 'incident-1' : null,
      eventCount: events,
      whyItMatters: points
          ? const [
              'Strict deadline imposed on blood centres across the state',
              'Mandates free blood for patients with rare disorders',
            ]
          : const [],
    );

Future<void> _show(
  WidgetTester tester,
  NewsArticle article,
  Size size, {
  required bool badge,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: ImmersiveArticleView(
          article: article,
          colors: AppColorScheme.dark,
          isLiked: false,
          isSaved: false,
          onLike: () {},
          onSave: () {},
          onNext: () {},
          adBadge: badge
              ? const SizedBox(key: _badge, height: AdMobStoryBadge.room)
              : null,
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Each line of words on the page: its size, and whether any of it was cut.
Map<String, (double?, bool)> _words(WidgetTester tester) => {
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.descendant(
      of: find.byKey(ImmersiveArticleView.storyPanelKey),
      matching: find.byType(RichText),
    ),
  ))
    paragraph.text.toPlainText(): (
      paragraph.text.style?.fontSize,
      paragraph.didExceedMaxLines,
    ),
};

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  const sizes = [
    Size(320, 568),
    Size(375, 667),
    Size(390, 844),
    Size(402, 874),
    Size(430, 932),
  ];
  final stories = {
    'short': _article(_short),
    'short with points': _article(_short, points: true),
    'long with points and chronology': _article(_long, points: true, events: 9),
    'long': _article(_long),
  };

  for (final size in sizes) {
    for (final MapEntry(key: name, value: story) in stories.entries) {
      testWidgets('The small ad never costs a word: $name at $size', (
        tester,
      ) async {
        // Once to load the fonts, which the first frame is set without.
        await _show(tester, story, size, badge: false);
        await tester.runAsync(GoogleFonts.pendingFonts);
        await tester.pumpWidget(const SizedBox());
        await _show(tester, story, size, badge: false);
        final without = _words(tester);
        await _show(tester, story, size, badge: true);
        expect(tester.takeException(), isNull);
        expect(_words(tester), without);
      });
    }
  }

  testWidgets('A story with room shows the small ad, points or not', (
    tester,
  ) async {
    for (final story in [_article(_short), _article(_short, points: true)]) {
      await _show(tester, story, const Size(402, 874), badge: true);
      expect(find.byKey(_badge), findsOneWidget);
    }
  });

  testWidgets('The small ad sits above "Why it matters"', (tester) async {
    await _show(
      tester,
      _article(_short, points: true),
      const Size(402, 874),
      badge: true,
    );
    expect(
      tester.getBottomLeft(find.byKey(_badge)).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.byKey(ImmersiveArticleView.whyItMattersKey)).dy,
      ),
    );
  });

  testWidgets('A full story shows none', (tester) async {
    await _show(
      tester,
      _article(_long, points: true, events: 9),
      const Size(320, 568),
      badge: true,
    );
    expect(find.byKey(_badge), findsNothing);
  });
}

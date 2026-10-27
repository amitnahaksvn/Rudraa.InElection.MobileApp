import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

const _summary =
    'Kolkata Police imposed three-day restrictions in central Kolkata '
    'following a deadly pandal stampede. Rescue and investigation efforts '
    'continue as officials review crowd management at major pandals across '
    'the city ahead of the final days of the festival.';

// As long as the feed's points run (about 40 to 55 characters), and longer.
const _points = [
  'Strict deadline imposed on blood centres across the state',
  'Mandates free blood for patients with rare disorders',
  'Enforces digital transparency and annual collection targets',
];

NewsArticle _article({List<String> why = _points, String summary = _summary}) =>
    NewsArticle(
      id: 'why',
      title: 'Kolkata Imposes Section 163 BNSS After Pandal Stampede Tragedy',
      summary: summary,
      source: 'IndiaDotCom',
      url: 'https://example.com/why',
      imageUrl: 'https://example.com/why.jpg',
      category: 'News',
      tags: const ['Kolkatapolice', 'Ajaynand', 'Chorbagan'],
      incidentId: 'incident-1',
      eventCount: 27,
      isTrending: true,
      whyItMatters: why,
    );

Future<void> _show(
  WidgetTester tester,
  NewsArticle article, {
  Size size = const Size(390, 844),
  bool light = false,
  bool animate = false,
  bool midFeed = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: light ? AppTheme.light() : AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: !animate),
        child: child!,
      ),
      home: Scaffold(
        body: ImmersiveArticleView(
          article: article,
          colors: light ? AppColorScheme.light : AppColorScheme.dark,
          isLiked: false,
          isSaved: false,
          onLike: () {},
          onSave: () {},
          // A story with another after it, as most of the feed is: no
          // "up to date" row under it.
          onNext: midFeed ? () {} : null,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('The feed’s points are read, blanks dropped', () {
    final article = NewsArticle.fromJson({
      'id': 'a',
      'whyItMatters': ['  First point. ', '', null, 'Second point'],
    });
    // A bare point is given its full stop.
    expect(article.whyItMatters, ['First point.', 'Second point.']);
    expect(NewsArticle.fromJson({'id': 'a'}).whyItMatters, isEmpty);
  });

  testWidgets('Why it matters follows the summary, before the chronology', (
    tester,
  ) async {
    await _show(tester, _article());
    final box = find.byKey(ImmersiveArticleView.whyItMattersKey);
    expect(box, findsOneWidget);
    // No drawn heading; screen readers still hear one.
    expect(find.text('Why it matters'), findsNothing);
    expect(tester.getSemantics(box).label, startsWith('Why it matters: '));
    final summary = tester.getRect(find.textContaining('Kolkata Police'));
    final chronology = tester.getRect(
      find.text('Story so far · 27 developments'),
    );
    expect(tester.getRect(box).top, greaterThan(summary.bottom));
    expect(tester.getRect(box).bottom, lessThan(chronology.top));
    // Two points at most, however many the feed sends.
    expect(find.text(_points[0]), findsOneWidget);
    expect(find.text(_points[1]), findsOneWidget);
    expect(find.text(_points[2]), findsNothing);
  });

  testWidgets('A story without points has no box', (tester) async {
    await _show(tester, _article(why: const []));
    expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsNothing);
    expect(find.textContaining('Kolkata Police'), findsOneWidget);
  });

  testWidgets('Every point carries a bullet, a single one too', (tester) async {
    await _show(
      tester,
      _article(why: const ['Keep crowds safe and rescue routes clear.']),
    );
    expect(
      find.text('Keep crowds safe and rescue routes clear.'),
      findsOneWidget,
    );
    expect(find.text('•'), findsOneWidget);
  });

  for (final light in [false, true]) {
    for (final size in const [Size(320, 568), Size(375, 667), Size(390, 844)]) {
      testWidgets(
        'Three long points fit at $size (${light ? 'light' : 'dark'}): '
        'nothing overflows, the summary and chronology stay',
        (tester) async {
          await _show(tester, _article(), size: size, light: light);
          expect(tester.takeException(), isNull);
          final panel = tester.getRect(
            find.byKey(ImmersiveArticleView.storyPanelKey),
          );
          final chronology = find.text('Story so far · 27 developments');
          expect(chronology.hitTestable(), findsOneWidget);
          expect(
            tester.getRect(chronology).bottom,
            lessThanOrEqualTo(panel.bottom),
          );
          // The summary is never squeezed out for the box.
          expect(find.textContaining('Kolkata Police'), findsOneWidget);
          final box = find.byKey(ImmersiveArticleView.whyItMattersKey);
          if (box.evaluate().isNotEmpty) {
            expect(
              tester.getRect(box).bottom,
              lessThan(tester.getRect(chronology).top),
            );
          }
        },
      );
    }
  }

  testWidgets('With no room for a point, the box steps aside', (tester) async {
    await _show(tester, _article(), size: const Size(320, 450));
    expect(tester.takeException(), isNull);
    expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsNothing);
    expect(find.textContaining('Kolkata Police'), findsOneWidget);
  });

  group('Every device shows the whole summary and both points', () {
    // A story from the feed whose summary was cut on every phone: its two
    // points took the room first, leaving it nine lines of eleven on an
    // iPhone 17 and four on an iPad, which gives this iPhone app a 375×667
    // window.
    const ccpaSummary =
        'The Central Consumer Protection Authority has taken regulatory action '
        'against seven online marketplaces for unauthorized listings and sales '
        'facilitation of hazardous explosive substances like ammonium nitrate '
        'and PETN. Authorities delisted nearly four thousand sellers across '
        'platforms including IndiaMART and ExportersIndia, while imposing '
        'financial penalties totaling thirty lakh rupees on Dial4Trade and '
        'ExportersIndia for violating consumer protection and explosives '
        'regulations.';
    final ccpa = NewsArticle(
      id: 'ccpa',
      title:
          'CCPA Cracks Down on Seven E-Commerce Platforms for Explosive '
          'Listings',
      summary: ccpaSummary,
      source: 'Mint',
      url: 'https://example.com/ccpa',
      imageUrl: 'https://example.com/ccpa.jpg',
      category: 'News',
      tags: const ['ccpa', 'indiamart', 'exportersindia'],
      whyItMatters: const [
        'Authorities delisted nearly four thousand unauthorized.',
        'Major e-commerce platforms faced heavy statutory.',
      ],
    );

    // The longest a summary runs: ingestion caps them at seventy words. Under
    // a two-line headline, with the chronology link and two of the feed's
    // longest points.
    const longestSummary =
        '$ccpaSummary Officials said audits of listings on other marketplaces '
        'would follow soon.';
    final longest = NewsArticle(
      id: 'longest',
      title:
          'Union Minister Ravneet Singh Bittu Confronts Chitta Ravana Burning '
          'In Punjab',
      summary: longestSummary,
      source: 'TimesOfIndia',
      url: 'https://example.com/longest',
      imageUrl: 'https://example.com/longest.jpg',
      category: 'News',
      tags: const ['punjab', 'ravneetbittu', 'chitta'],
      incidentId: 'incident-2',
      eventCount: 16,
      whyItMatters: const [
        'Authorities delisted nearly four thousand unauthorized.',
        'Highlights corporate accountability in workplace safety',
      ],
    );

    // Measured in the app's own fonts, which the cut depends on.
    Future<void> showInAppFonts(
      WidgetTester tester,
      NewsArticle article,
      Size size,
    ) async {
      await _show(tester, article, size: size, light: true, midFeed: true);
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pump();
    }

    Text summaryText(WidgetTester tester, NewsArticle article) =>
        tester.widget<Text>(find.text(article.summary));

    void expectAllShown(WidgetTester tester, NewsArticle article, Size size) {
      expect(tester.takeException(), isNull);
      final paragraph = tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: find.text(article.summary),
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'summary cut');
      for (final point in article.whyItMatters) {
        expect(find.text(point), findsOneWidget, reason: 'point hidden');
      }
      expect(
        tester.getRect(find.byKey(ImmersiveArticleView.whyItMattersKey)).top,
        greaterThan(tester.getRect(find.text(article.summary)).bottom),
      );
      // The photograph is never made smaller to fit the story.
      expect(
        tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey)).top,
        moreOrLessEquals(
          size.height * ImmersiveArticleView.photoHeightFraction,
        ),
      );
    }

    test('The longest summary is the seventy words ingestion allows', () {
      expect(longestSummary.split(' ').length, 70);
    });

    // The feed's height on each: the screen, or the tablet's 600pt column,
    // less the menu and the bottom inset.
    const sizes = {
      'an iPad (the iPhone window)': Size(375, 580),
      'an iPhone SE': Size(375, 603),
      'an iPhone 13 mini': Size(375, 714),
      'an iPhone 16e': Size(390, 746),
      'an iPhone 17 / 17 Pro / 18 Pro': Size(402, 776),
      'an iPhone 14 Plus': Size(428, 828),
      'an iPhone 17 Pro Max': Size(440, 858),
      'a 360x760 Android phone': Size(360, 672),
      'a 360x800 Android phone': Size(360, 688),
      'a Pixel 7': Size(393, 785),
      'a Galaxy S Ultra': Size(412, 827),
      'an Android tablet in landscape': Size(600, 688),
      'an Android tablet in portrait': Size(600, 1168),
    };
    for (final MapEntry(key: device, value: size) in sizes.entries) {
      testWidgets('on $device', (tester) async {
        await showInAppFonts(tester, ccpa, size);
        expectAllShown(tester, ccpa, size);
      });
      // The iPad's iPhone window is the one place two points do not always
      // fit under seventy words; the summary still does, below.
      if (size != const Size(375, 580)) {
        testWidgets('on $device, at seventy words', (tester) async {
          await showInAppFonts(tester, longest, size);
          expectAllShown(tester, longest, size);
        });
      }
    }

    testWidgets('A story that fits keeps the reading size', (tester) async {
      await showInAppFonts(tester, ccpa, const Size(428, 828));
      expect(summaryText(tester, ccpa).style!.fontSize, 15);
    });

    testWidgets('Where it does not, the text is set smaller rather than cut', (
      tester,
    ) async {
      await showInAppFonts(tester, longest, const Size(402, 776));
      final size = summaryText(tester, longest).style!.fontSize!;
      expect(size, lessThan(15));
      expect(size, greaterThanOrEqualTo(11));
    });

    testWidgets('At seventy words in the iPad window the summary stays whole', (
      tester,
    ) async {
      await showInAppFonts(tester, longest, const Size(375, 580));
      expect(tester.takeException(), isNull);
      expect(
        tester
            .renderObject<RenderParagraph>(
              find
                  .descendant(
                    of: find.text(longestSummary),
                    matching: find.byType(RichText),
                  )
                  .first,
            )
            .didExceedMaxLines,
        isFalse,
      );
    });
  });

  testWidgets('Without a summary the box still shows', (tester) async {
    await _show(tester, _article(summary: ''));
    expect(tester.takeException(), isNull);
    expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsOneWidget);
  });

  double pointOpacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.text(_points[0]), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  double bulbScale(WidgetTester tester) => tester
      .widget<Transform>(
        find
            .ancestor(
              of: find.byIcon(Icons.lightbulb),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('The points rise in once; the bulb keeps breathing', (
    tester,
  ) async {
    await _show(tester, _article(), animate: true);
    expect(pointOpacity(tester), lessThan(0.05));
    await tester.pump(const Duration(seconds: 1));
    expect(pointOpacity(tester), 1);

    // Up and down, over and over, while the story is on screen.
    final seen = <double>{};
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      seen.add((bulbScale(tester) * 1000).round() / 1000);
    }
    expect(seen.length, greaterThan(4));
    expect(seen.reduce((a, b) => a > b ? a : b), greaterThan(1.05));
    expect(seen.reduce((a, b) => a < b ? a : b), lessThan(1.02));
    await tester.pump(const Duration(seconds: 10));
    final later = bulbScale(tester);
    await tester.pump(const Duration(milliseconds: 250));
    expect(bulbScale(tester), isNot(later));
    expect(pointOpacity(tester), 1);
  });

  testWidgets('With animations off the points are simply there', (
    tester,
  ) async {
    await _show(tester, _article());
    expect(pointOpacity(tester), 1);
    expect(find.byIcon(Icons.lightbulb), findsOneWidget);
    expect(bulbScale(tester), 1);
    await tester.pump(const Duration(seconds: 2));
    expect(bulbScale(tester), 1);
  });
}

import 'package:flutter/material.dart';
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
    expect(article.whyItMatters, ['First point.', 'Second point']);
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
    await _show(tester, _article(), size: const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.byKey(ImmersiveArticleView.whyItMattersKey), findsNothing);
    expect(find.textContaining('Kolkata Police'), findsOneWidget);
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

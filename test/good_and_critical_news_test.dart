import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/news/presentation/widgets/story_mark.dart';

NewsArticle _story({
  String impact = 'Medium',
  bool goodNews = false,
  bool trending = false,
}) => NewsArticle.fromJson({
  'id': 'story',
  'title': 'A story',
  'summary': 'What happened.',
  'source': 'Example source',
  'url': 'https://example.com/story',
  'imageUrl': 'https://example.com/story.jpg',
  'impact': impact,
  'goodNews': goodNews,
  'isTrending': trending,
});

Widget _view(
  NewsArticle article, {
  AppColorScheme colors = AppColorScheme.dark,
  bool goodNewsTab = false,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  ),
  home: Scaffold(
    body: ImmersiveArticleView(
      article: article,
      colors: colors,
      isLiked: false,
      isSaved: false,
      onLike: () {},
      onSave: () {},
      goodNewsTab: goodNewsTab,
    ),
  ),
);

Color? _panelEdge(WidgetTester tester) {
  final panel = tester.widget<Container>(
    find
        .descendant(
          of: find.byKey(ImmersiveArticleView.storyPanelKey),
          matching: find.byType(Container),
        )
        .first,
  );
  return ((panel.decoration as BoxDecoration).border as Border).top.color;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('Good news is read from the API and is false where it says nothing', () {
    expect(
      NewsArticle.fromJson({'id': 'a', 'goodNews': true}).isGoodNews,
      isTrue,
    );
    expect(NewsArticle.fromJson({'id': 'a'}).isGoodNews, isFalse);
    expect(
      NewsArticle.fromJson({'id': 'a', 'goodNews': 'true'}).isGoodNews,
      isFalse,
    );
  });

  test('Critical wins when a story is both critical and good news', () {
    expect(
      storyMark(_story(impact: 'Critical', goodNews: true)),
      StoryMark.critical,
    );
    expect(storyMark(_story(impact: 'Breaking')), StoryMark.critical);
    expect(storyMark(_story(goodNews: true)), StoryMark.goodNews);
    expect(storyMark(_story(impact: 'High')), isNull);
  });

  test('Trending wins over good news, and critical wins over both', () {
    expect(storyMark(_story(trending: true)), StoryMark.trending);
    expect(
      storyMark(_story(trending: true, goodNews: true)),
      StoryMark.trending,
    );
    expect(
      storyMark(_story(impact: 'Critical', trending: true, goodNews: true)),
      StoryMark.critical,
    );
  });

  testWidgets('An ordinary story carries no badge and the plain panel edge', (
    tester,
  ) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(impact: 'High')));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.criticalScrimKey), findsNothing);
    expect(_panelEdge(tester), isNot(StoryMark.lightRed));
    expect(_panelEdge(tester), isNot(StoryMark.lightGreen));
  });

  testWidgets('A critical story is badged on the photo and edged in red', (
    tester,
  ) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(impact: 'Critical')));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsOneWidget);
    expect(find.bySemanticsLabel('Breaking'), findsOneWidget);
    // The photograph reddens towards the panel too.
    expect(find.byKey(ImmersiveArticleView.criticalScrimKey), findsOneWidget);
    expect(
      tester.getRect(find.byKey(ImmersiveArticleView.criticalBadgeKey)).bottom,
      lessThan(
        tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey)).top,
      ),
    );
    expect(_panelEdge(tester), StoryMark.lightRed);
  });

  testWidgets('Good news yields its badge to critical, which turns green', (
    tester,
  ) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(impact: 'Critical', goodNews: true)));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsOneWidget);
    expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.criticalTrendingKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.criticalIconKey), findsOneWidget);
    final pill = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(ImmersiveArticleView.criticalBadgeKey),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(
      ((pill.decoration as BoxDecoration).gradient as LinearGradient).colors,
      [StoryMark.goodFrom, StoryMark.goodTo],
    );
    // The card takes the badge's colour.
    expect(_panelEdge(tester), StoryMark.lightGreen);
  });

  testWidgets(
    'A good-news story is badged and edged in green, in either theme',
    (tester) async {
      await phone(tester);
      await tester.pumpWidget(_view(_story(goodNews: true)));
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsOneWidget);
      expect(find.text('Good news'), findsOneWidget);
      expect(_panelEdge(tester), StoryMark.lightGreen);

      await tester.pumpWidget(
        _view(_story(goodNews: true), colors: AppColorScheme.light),
      );
      await tester.pump();
      expect(_panelEdge(tester), StoryMark.green);
    },
  );

  testWidgets(
    'A trending story is badged and edged in orange, in either theme',
    (tester) async {
      await phone(tester);
      await tester.pumpWidget(_view(_story(trending: true)));
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsOneWidget);
      expect(find.text('Trending'), findsOneWidget);
      expect(_panelEdge(tester), StoryMark.lightOrange);

      await tester.pumpWidget(
        _view(_story(trending: true), colors: AppColorScheme.light),
      );
      await tester.pump();
      expect(_panelEdge(tester), StoryMark.orange);
    },
  );

  testWidgets(
    'A story that is trending and good news shows trending, in green',
    (tester) async {
      await phone(tester);
      await tester.pumpWidget(_view(_story(goodNews: true, trending: true)));
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsOneWidget);
      expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
      expect(find.text('Good news'), findsNothing);
      final pill = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byKey(ImmersiveArticleView.trendingBadgeKey),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        ((pill.decoration as BoxDecoration).gradient as LinearGradient).colors,
        [StoryMark.goodFrom, StoryMark.goodTo],
      );
      expect(_panelEdge(tester), StoryMark.lightGreen);
    },
  );

  testWidgets('The Good News tab shows the good-news badge and nothing else', (
    tester,
  ) async {
    await phone(tester);
    for (final story in [
      _story(goodNews: true),
      _story(goodNews: true, trending: true),
      _story(impact: 'Critical', goodNews: true),
      _story(impact: 'Critical', goodNews: true, trending: true),
    ]) {
      await tester.pumpWidget(_view(story, goodNewsTab: true));
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsOneWidget);
      expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsNothing);
      expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsNothing);
      expect(_panelEdge(tester), StoryMark.lightGreen);
    }
  });

  List<Color> pillColors(WidgetTester tester) {
    final pill = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(ImmersiveArticleView.criticalBadgeKey),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    return ((pill.decoration as BoxDecoration).gradient as LinearGradient)
        .colors;
  }

  testWidgets(
    'Critical and trending show one critical badge with the trending mark',
    (tester) async {
      await phone(tester);
      await tester.pumpWidget(
        _view(_story(impact: 'Critical', trending: true)),
      );
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsOneWidget);
      // The trend line replaces the burst: one icon in the badge.
      expect(
        find.byKey(ImmersiveArticleView.criticalTrendingKey),
        findsOneWidget,
      );
      expect(find.byKey(ImmersiveArticleView.criticalIconKey), findsNothing);
      expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsNothing);
      expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
      expect(pillColors(tester), [
        StoryMark.criticalFrom,
        StoryMark.criticalTo,
      ]);
      // Not good news, so the card stays critical's red.
      expect(_panelEdge(tester), StoryMark.lightRed);
    },
  );

  testWidgets(
    'Critical, trending and good news show critical with the mark, in green',
    (tester) async {
      await phone(tester);
      await tester.pumpWidget(
        _view(_story(impact: 'Critical', goodNews: true, trending: true)),
      );
      await tester.pump();
      expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsOneWidget);
      // The trend line replaces the burst: one icon in the badge.
      expect(
        find.byKey(ImmersiveArticleView.criticalTrendingKey),
        findsOneWidget,
      );
      expect(find.byKey(ImmersiveArticleView.criticalIconKey), findsNothing);
      expect(find.byKey(ImmersiveArticleView.trendingBadgeKey), findsNothing);
      expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
      expect(pillColors(tester), [StoryMark.goodFrom, StoryMark.goodTo]);
      expect(_panelEdge(tester), StoryMark.lightGreen);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('The trending and good-news pills are the same size', (
    tester,
  ) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(trending: true)));
    await tester.pump();
    final trending = tester.getSize(
      find.byKey(ImmersiveArticleView.trendingBadgeKey),
    );
    await tester.pumpWidget(_view(_story(goodNews: true)));
    await tester.pump();
    final good = tester.getSize(
      find.byKey(ImmersiveArticleView.goodNewsBadgeKey),
    );
    expect(trending.height, moreOrLessEquals(good.height, epsilon: 1));
  });
}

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

Widget _view(NewsArticle article, {AppColorScheme colors = AppColorScheme.dark}) =>
    MaterialApp(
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
    expect(NewsArticle.fromJson({'id': 'a', 'goodNews': true}).isGoodNews, isTrue);
    expect(NewsArticle.fromJson({'id': 'a'}).isGoodNews, isFalse);
    expect(NewsArticle.fromJson({'id': 'a', 'goodNews': 'true'}).isGoodNews, isFalse);
  });

  test('Critical wins when a story is both critical and good news', () {
    expect(storyMark(_story(impact: 'Critical', goodNews: true)), StoryMark.critical);
    expect(storyMark(_story(impact: 'Breaking')), StoryMark.critical);
    expect(storyMark(_story(goodNews: true)), StoryMark.goodNews);
    expect(storyMark(_story(impact: 'High')), isNull);
  });

  testWidgets('An ordinary story carries no badge and the plain panel edge', (tester) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(impact: 'High')));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsNothing);
    expect(find.byKey(ImmersiveArticleView.criticalScrimKey), findsNothing);
    expect(_panelEdge(tester), isNot(StoryMark.lightRed));
    expect(_panelEdge(tester), isNot(StoryMark.lightGreen));
  });

  testWidgets('A critical story is badged on the photo and edged in red', (tester) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(impact: 'Critical')));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.criticalBadgeKey), findsOneWidget);
    expect(find.bySemanticsLabel('Critical'), findsOneWidget);
    // The photograph reddens towards the panel too.
    expect(find.byKey(ImmersiveArticleView.criticalScrimKey), findsOneWidget);
    expect(
      tester.getRect(find.byKey(ImmersiveArticleView.criticalBadgeKey)).bottom,
      lessThan(tester.getRect(find.byKey(ImmersiveArticleView.storyPanelKey)).top),
    );
    expect(_panelEdge(tester), StoryMark.lightRed);
  });

  testWidgets('A good-news story is badged and edged in green, in either theme', (tester) async {
    await phone(tester);
    await tester.pumpWidget(_view(_story(goodNews: true)));
    await tester.pump();
    expect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey), findsOneWidget);
    expect(find.text('Good news'), findsOneWidget);
    expect(_panelEdge(tester), StoryMark.lightGreen);

    await tester.pumpWidget(_view(_story(goodNews: true), colors: AppColorScheme.light));
    await tester.pump();
    expect(_panelEdge(tester), StoryMark.green);
  });

  testWidgets('All three badges fit beside each other with trending last', (tester) async {
    await phone(tester);
    await tester.pumpWidget(
      _view(_story(impact: 'Critical', goodNews: true, trending: true)),
    );
    await tester.pump();
    final critical = tester.getRect(find.byKey(ImmersiveArticleView.criticalBadgeKey));
    final good = tester.getRect(find.byKey(ImmersiveArticleView.goodNewsBadgeKey));
    final trending = tester.getRect(find.byKey(ImmersiveArticleView.trendingBadgeKey));
    expect(critical.right, lessThanOrEqualTo(good.left));
    expect(good.right, lessThanOrEqualTo(trending.left));
    expect(tester.takeException(), isNull);
  });
}

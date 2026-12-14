import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/candidates/presentation/pages/person_profile_page.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/event_insight_sheet.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

NewsArticle _article(Map<String, dynamic>? insight) => NewsArticle.fromJson({
  'id': 'a1',
  'title': 'Yogi Adityanath dismisses friction with NDA allies',
  'summary': 'The CM said there was no confusion over seat sharing.',
  'newsFeed': true,
  'imageUrl': 'https://example.com/a.jpg',
  'insight': ?insight,
});

const _insight = {
  'what': 'Yogi Adityanath dismissed talk of friction with NDA allies.',
  'why': null,
  'target': 'NDA constituents',
  'people': [
    {
      'name': 'Chirag Paswan',
      'role': 'mentioned',
      'office': 'Union minister',
      'personId': 7,
      'photoUrl': null,
    },
    {'name': 'Yogi Adityanath', 'role': 'actor', 'office': 'Chief Minister'},
  ],
};

Widget _view(NewsArticle article) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  ),
  home: Scaffold(
    body: ImmersiveArticleView(
      article: article,
      colors: AppColorScheme.light,
      isLiked: false,
      isSaved: false,
      onLike: () {},
      onSave: () {},
    ),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('An insight is read from the API, and an empty one is none', () {
    final a = _article(_insight);
    expect(a.insight!.what, startsWith('Yogi Adityanath dismissed'));
    expect(a.insight!.why, isNull);
    expect(a.insight!.people.map((p) => p.personId), [7, null]);
    expect(_article({'what': ' ', 'people': []}).insight, isNull);
    expect(_article(null).insight, isNull);
  });

  testWidgets('Switched off, a story with an insight shows no badge', (
    tester,
  ) async {
    await tester.pumpWidget(_view(_article(_insight)));
    await tester.pump();
    expect(find.byKey(EventInsightBadge.badgeKey), findsNothing);
  });

  testWidgets('A story without an insight shows no badge', (tester) async {
    showWhoAndWhy = true;
    addTearDown(() => showWhoAndWhy = false);
    await tester.pumpWidget(_view(_article(null)));
    await tester.pump();
    expect(find.byKey(EventInsightBadge.badgeKey), findsNothing);
  });

  testWidgets(
    'The badge opens who, what and at whom; no "why" the report never gave; '
    'a linked leader opens their profile',
    (tester) async {
      showWhoAndWhy = true;
      addTearDown(() => showWhoAndWhy = false);
      await tester.pumpWidget(_view(_article(_insight)));
      await tester.pump();
      await tester.tap(find.byKey(EventInsightBadge.badgeKey));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Yogi Adityanath dismissed talk of friction with NDA allies.',
        ),
        findsOneWidget,
      );
      expect(find.text('NDA constituents'), findsOneWidget);
      expect(find.text('WHY'), findsNothing);
      // The one who acted comes first.
      final yogi = tester.getTopLeft(find.text('Yogi Adityanath')).dy;
      final chirag = tester.getTopLeft(find.text('Chirag Paswan')).dy;
      expect(yogi, lessThan(chirag));

      await tester.tap(find.text('Yogi Adityanath'));
      await tester.pump();
      expect(
        find.byType(PersonProfilePage),
        findsNothing,
        reason: 'not linked: a name only',
      );
      await tester.tap(find.text('Chirag Paswan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PersonProfilePage), findsOneWidget);
    },
  );
}

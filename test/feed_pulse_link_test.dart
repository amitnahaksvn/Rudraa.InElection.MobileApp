import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/data/pulse_index.dart';

NewsArticle _article() => NewsArticle.fromJson({
  'id': 'a1',
  'title': 'SP says it will sweep Uttar Pradesh',
  'summary': 'Seat talks begin.',
  'newsFeed': true,
  'incidentId': 'inc1',
  'eventCount': 6,
});

Widget _view() => MaterialApp(
  home: Scaffold(
    body: ImmersiveArticleView(
      article: _article(),
      colors: AppColorScheme.dark,
      isLiked: false,
      isSaved: false,
      onLike: () {},
      onSave: () {},
    ),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => PulseIndex.instance.setForTest(const []));

  testWidgets('A story in a Pulse event offers Story so far and Pulse', (
    tester,
  ) async {
    PulseIndex.instance.setForTest(const [
      PulseEvent(
        incidentId: 'inc1',
        name: 'Uttar Pradesh Election 2027',
        status: 'Upcoming',
        type: 'StateElection',
      ),
    ]);
    await tester.pumpWidget(_view());
    await tester.pump();

    expect(find.text('PULSE'), findsOneWidget);
    expect(find.text('Uttar Pradesh Election 2027'), findsOneWidget);
    expect(find.text('STORY SO FAR'), findsOneWidget);
    expect(find.text('6 developments'), findsOneWidget);

    // The two tiles share the row equally.
    Size tile(String label) => tester.getSize(
      find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first,
    );
    expect(tile('STORY SO FAR'), tile('PULSE'));
  });

  testWidgets('A story outside Pulse keeps the plain Story so far row', (
    tester,
  ) async {
    PulseIndex.instance.setForTest(const []);
    await tester.pumpWidget(_view());
    await tester.pump();

    expect(find.text('PULSE'), findsNothing);
    expect(find.textContaining('Story so far'), findsOneWidget);
  });
}

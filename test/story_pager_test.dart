import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/pages/story_pager_page.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';

/// Reading a story development by development.
///
/// The chronology hands this route its developments newest first; the route
/// lays them out so that time runs left to right, which is the direction a
/// reader expects a sequence to run in.

NewsArticle development(String id, String title, {int hoursAgo = 1}) =>
    NewsArticle(
      id: id,
      title: title,
      summary: 'What happened.',
      source: 'Example source',
      url: 'https://example.com/$id',
      category: 'City',
      incidentId: 'incident',
      publishedAt: DateTime.now().toUtc().subtract(Duration(hours: hoursAgo)),
    );

/// Newest first, as the chronology gives them.
final latest = development('latest', 'The ruling lands', hoursAgo: 1);
final middle = development('middle', 'A minister responds', hoursAgo: 5);
final oldest = development('oldest', 'The case is filed', hoursAgo: 30);

class FakeTimeline extends NewsRepository {
  final List<NewsArticle> earlier;
  int calls = 0;

  FakeTimeline(this.earlier) : super(client: const ApiClient());

  @override
  Future<StoryTimeline> getTimeline(String incidentId, {String? before}) async {
    calls++;
    return StoryTimeline(description: '', items: earlier, nextCursor: null);
  }
}

Future<void> open(
  WidgetTester tester, {
  List<NewsArticle>? events,
  int at = 1,
  String? cursor,
  NewsRepository? repository,
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.pumpWidget(
    BlocProvider(
      create: (_) => ReelBloc(
        NewsRepository(),
        NewsInteractionRepository(const ApiClient()),
      ),
      child: MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: StoryPagerPage(
          events: events ?? [latest, middle, oldest],
          initialIndex: at,
          cursor: cursor,
          incidentId: 'incident',
          repository: repository,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A drag whose direction is named the way the reader would name it.
Future<void> swipe(WidgetTester tester, {required bool towardsEarlier}) async {
  // Three quarters of the page. Half lands exactly on the threshold PageView
  // settles from, so a page-wide drag is the difference between a test that
  // describes the gesture and one that describes the rounding.
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  await tester.drag(
    find.byType(PageView),
    Offset(towardsEarlier ? width * 0.75 : width * -0.75, 0),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Opens on the development the reader chose', (tester) async {
    await open(tester);
    expect(find.text(middle.title), findsOneWidget);
  });

  testWidgets('Swiping back goes earlier, swiping on goes later', (
    tester,
  ) async {
    await open(tester);
    // Left is earlier, as a timeline is drawn: pulling the page rightwards
    // brings back what came before.
    await swipe(tester, towardsEarlier: true);
    expect(find.text(oldest.title), findsOneWidget);
    await swipe(tester, towardsEarlier: false);
    expect(find.text(middle.title), findsOneWidget);
    await swipe(tester, towardsEarlier: false);
    expect(find.text(latest.title), findsOneWidget);
  });

  // Every card in the deck carries a rail, and the neighbours' are on screen
  // at the edges — so the one the reader can actually reach is the one whose
  // centre is hit-testable.
  Finder step(String label) => find.text(label).hitTestable();

  testWidgets('The rail steps the same way the swipe does', (tester) async {
    await open(tester);
    await tester.tap(step('Earlier'));
    await tester.pumpAndSettle();
    expect(find.text(oldest.title), findsOneWidget);
    await tester.tap(step('Later'));
    await tester.pumpAndSettle();
    expect(find.text(middle.title), findsOneWidget);
  });

  testWidgets('The rail keeps both ends in place at the ends of the story', (
    tester,
  ) async {
    // Nothing later than the latest development, and the row still holds its
    // place rather than shifting under the reader's thumb.
    await open(tester, at: 0);
    expect(step('Later'), findsOneWidget);
    expect(step('Earlier'), findsOneWidget);
    await tester.tap(step('Later'));
    await tester.pumpAndSettle();
    expect(find.text(latest.title), findsOneWidget);
  });

  testWidgets('Reaching the oldest loaded development fetches earlier ones', (
    tester,
  ) async {
    final beginning = development('beginning', 'Where it started', hoursAgo: 90);
    final repository = FakeTimeline([beginning]);
    await open(
      tester,
      at: 0,
      cursor: '30',
      repository: repository,
    );
    // Two developments from the end is close enough to ask for the next page,
    // so the swipe that needs them has somewhere to land.
    await swipe(tester, towardsEarlier: true);
    await tester.pumpAndSettle();
    expect(repository.calls, greaterThan(0));
    await swipe(tester, towardsEarlier: true);
    await swipe(tester, towardsEarlier: true);
    expect(find.text(beginning.title), findsOneWidget);
  });

  testWidgets('A story that cannot load more simply stops at its oldest', (
    tester,
  ) async {
    await open(tester, at: 2);
    expect(find.text(oldest.title), findsOneWidget);
    await swipe(tester, towardsEarlier: true);
    // Still there: there is nothing earlier to reach.
    expect(find.text(oldest.title), findsOneWidget);
  });

  testWidgets('The neighbouring developments show at the edges', (
    tester,
  ) async {
    // What makes the swipe legible before the reader has touched anything.
    await open(tester);
    expect(find.text(latest.title), findsOneWidget);
    expect(find.text(middle.title), findsOneWidget);
    expect(find.text(oldest.title), findsOneWidget);
  });

  testWidgets('The way into the chronology is not offered from inside it', (
    tester,
  ) async {
    // The reader has just come from that list, and it is still underneath this
    // route; the line it used to occupy is the rail.
    await open(tester);
    expect(find.textContaining('Story so far'), findsNothing);
  });
}

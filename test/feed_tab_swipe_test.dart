// A sideways swipe on the feed moves between its tabs; up and down still page
// the stories, and a swipe from the screen's edge is left to the system.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';

void main() {
  late FeedTab tab;
  late PageController stories;

  Future<void> pumpFeed(WidgetTester tester, FeedTab start) async {
    tab = start;
    stories = PageController();
    addTearDown(stories.dispose);
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => FeedTabSwipe(
            tab: tab,
            onTab: (next) => setState(() => tab = next),
            child: PageView.builder(
              controller: stories,
              scrollDirection: Axis.vertical,
              itemCount: 5,
              itemBuilder: (_, i) => Center(child: Text('Story $i')),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('right to left goes to the next tab, left to right back', (
    tester,
  ) async {
    await pumpFeed(tester, FeedTab.forYou);
    await tester.flingFrom(const Offset(300, 400), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(tab, FeedTab.aroundYou);
    await tester.flingFrom(const Offset(100, 400), const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(tab, FeedTab.forYou);
  });

  testWidgets('a slow drag across a fair part of the width switches too', (
    tester,
  ) async {
    await pumpFeed(tester, FeedTab.top);
    await tester.timedDragFrom(
      const Offset(300, 400),
      const Offset(-150, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(tab, FeedTab.goodNews);
  });

  testWidgets('a short slow nudge does not', (tester) async {
    await pumpFeed(tester, FeedTab.top);
    await tester.timedDragFrom(
      const Offset(300, 400),
      const Offset(-40, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(tab, FeedTab.top);
  });

  testWidgets('it stops at the first and the last tab', (tester) async {
    await pumpFeed(tester, FeedTab.forYou);
    await tester.flingFrom(const Offset(100, 400), const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(tab, FeedTab.forYou);

    await pumpFeed(tester, FeedTab.shown.last);
    await tester.flingFrom(const Offset(300, 400), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(tab, FeedTab.shown.last);
  });

  test('Watch Next is hidden while it is switched off', () {
    expect(FeedTab.shown.contains(FeedTab.watchNext), kWatchNextEnabled);
    expect(
      FeedTab.shown.last,
      kWatchNextEnabled ? FeedTab.watchNext : FeedTab.vitals,
    );
  });

  testWidgets('a swipe from the very edge is the system’s, not a tab change', (
    tester,
  ) async {
    await pumpFeed(tester, FeedTab.following);
    await tester.flingFrom(const Offset(5, 400), const Offset(250, 0), 800);
    await tester.pumpAndSettle();
    expect(tab, FeedTab.following);
  });

  testWidgets('up and down still page the stories, on the same tab', (
    tester,
  ) async {
    await pumpFeed(tester, FeedTab.forYou);
    await tester.flingFrom(const Offset(200, 600), const Offset(0, -400), 1500);
    await tester.pumpAndSettle();
    expect(stories.page, 1);
    expect(tab, FeedTab.forYou);
  });

  testWidgets('a tab slides in from the side it sits on', (tester) async {
    var shown = FeedTab.forYou;
    late StateSetter show;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            show = setState;
            return TabSlide(
              tab: shown,
              child: SizedBox.expand(child: Text(shown.name)),
            );
          },
        ),
      ),
    );
    double left(FeedTab tab) => tester.getTopLeft(find.text(tab.name)).dx;
    final width = tester.getSize(find.byType(TabSlide)).width;

    Future<void> change(FeedTab from, FeedTab to, {required int side}) async {
      show(() => shown = to);
      await tester.pump();
      await tester.pump(TabSlide.duration ~/ 3);
      // Both on screen, edge to edge, each moving off or in from its own side.
      expect(left(to) * side, greaterThan(0));
      expect(left(from) * side, lessThan(0));
      expect(left(to) - left(from), closeTo(width * side, 0.5));
      await tester.pumpAndSettle();
      expect(left(to), 0);
      expect(find.text(from.name), findsNothing);
    }

    await change(FeedTab.forYou, FeedTab.aroundYou, side: 1);
    await change(FeedTab.aroundYou, FeedTab.forYou, side: -1);
  });
}

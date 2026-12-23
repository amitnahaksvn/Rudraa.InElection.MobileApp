import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/ads/data/feed_ad_layout.dart';

void main() {
  test('An ad goes after every N stories, never last', () {
    final layout = FeedAdLayout<String>(5);
    // 12 stories, reader on the first: the slot after story 4 (the fifth) is open.
    expect(layout.nextOpenSlot(12, 0), 4);
    layout.place(4, 'ad-1');
    expect(layout.nextOpenSlot(12, 0), 9);
    layout.place(9, 'ad-2');
    expect(layout.nextOpenSlot(12, 0), isNull);
    expect(layout.pageCount(12), 14);

    final pages = [
      for (var p = 0; p < 14; p++)
        layout.slotAt(p, 12).isAd
            ? layout.slotAt(p, 12).ad!
            : 'story ${layout.slotAt(p, 12).card}',
    ];
    expect(pages, [
      'story 0',
      'story 1',
      'story 2',
      'story 3',
      'story 4',
      'ad-1',
      'story 5',
      'story 6',
      'story 7',
      'story 8',
      'story 9',
      'ad-2',
      'story 10',
      'story 11',
    ]);
    expect(layout.pageOfCard(10, 12), 12);
  });

  test('Uneven gaps: 7 stories, then 5, 6, 5, and again', () {
    final layout = FeedAdLayout<String>(7, less: FeedAdLayout.varied);
    // As story numbers, counted from one.
    expect(
      [for (final c in layout.slots(50)) c + 1],
      [7, 12, 18, 23, 30, 35, 41, 46],
    );
    expect(layout.isSlot(11), isTrue);
    expect(layout.isSlot(13), isFalse);
    expect(layout.nextOpenSlot(50, 0), 6);
    layout.place(6, 'ad-1');
    expect(layout.nextOpenSlot(50, 0), 11);
  });

  test('No slot after the last story: the ad would end the feed', () {
    final layout = FeedAdLayout<String>(5);
    expect(layout.nextOpenSlot(5, 0), isNull, reason: 'story 4 is the last');
    expect(layout.nextOpenSlot(6, 0), 4);
  });

  test('A slot the reader is about to reach, or has passed, is given up', () {
    final layout = FeedAdLayout<String>(5);
    // On story 3, the slot after story 4 would be the page after next... page 5,
    // and 5 >= 3 + 2, so it is still open.
    expect(layout.nextOpenSlot(12, 3), 4);
    // On story 4 the ad would be the very next page, which may already be built.
    expect(layout.nextOpenSlot(12, 4), 9);
    // And it stays given up, even if the reader scrolls back.
    expect(layout.nextOpenSlot(12, 0), 9);
  });

  test(
    'Placing an ad ahead never moves the pages already behind the reader',
    () {
      final layout = FeedAdLayout<String>(5);
      final before = [for (var p = 0; p <= 6; p++) layout.slotAt(p, 20).card];
      layout.place(9, 'ad');
      final after = [for (var p = 0; p <= 6; p++) layout.slotAt(p, 20).card];
      expect(after, before);
    },
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

Map<String, dynamic> _event(
  int rank,
  String headline, {
  List<String> related = const [],
}) => {
  'rank': rank,
  'eventId': 'e$rank',
  'headline': headline,
  'summary': 'What happened.',
  'date': '2026-10-20',
  'source': 'NDTV',
  'url': 'https://ndtv.example/$rank',
  'related': [
    for (final (i, r) in related.indexed)
      {
        'eventId': 'r$rank$i',
        'headline': r,
        'summary': '',
        'date': '2026-10-20',
        'source': 'PTI',
        'url': 'https://pti.example/$rank/$i',
      },
  ],
};

/// A day whose overview names its stories, as the API writes it: not in the
/// events' order, a long headline cut short and closed with a full stop, and
/// one line naming a related report rather than the event's own headline.
Map<String, dynamic> _day() => {
  'kind': 'day',
  'start': '2026-10-20',
  'end': '2026-10-20',
  'overview':
      'India-New Zealand Free Trade Agreement Officially Enters Into Effect | '
      'West Bengal Government Orders Safety Review of Kolkata Pandals After. | '
      'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur | '
      'A story the day did not carry',
  'events': [
    _event(
      1,
      'RSS Chief Mohan Bhagwat Urges Government To Act',
      related: [
        'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur',
      ],
    ),
    _event(
      2,
      'West Bengal Government Orders Safety Review of Kolkata Pandals After '
      'Stampede',
    ),
    _event(
      3,
      'India-New Zealand Free Trade Agreement Officially Enters Into Effect',
    ),
  ],
};

class _Summaries extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [_day()],
  });
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  final period = SummaryPage.fromJson({
    'items': [_day()],
  }).items.single;

  test('An overview line finds the story it names', () {
    expect(
      period.eventForOverviewLine(
        'India-New Zealand Free Trade Agreement Officially Enters Into Effect',
      ),
      2,
    );
    // Cut short, and closed with a full stop the headline doesn't have.
    expect(
      period.eventForOverviewLine(
        'West Bengal Government Orders Safety Review of Kolkata Pandals After.',
      ),
      1,
    );
    // A related report's headline leads to the event it belongs to.
    expect(
      period.eventForOverviewLine(
        'RSS Chief Mohan Bhagwat Concludes Centenary Celebrations In Nagpur',
      ),
      0,
    );
    expect(period.eventForOverviewLine('A story the day did not carry'), null);
    // Too little left to tell one story from another.
    expect(period.eventForOverviewLine('India.'), null);
  });

  testWidgets(
    'A swipe reaches the next story, one at a time, with the same layout',
    (tester) async {
      tester.view.physicalSize = const Size(400, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: NewsSummaryPage(repository: _Summaries()),
        ),
      );
      await tester.pumpAndSettle();
      final stories = find.byType(PageView).at(1);
      // The segments along the top, lit up to the story on screen.
      List<bool> lit() => tester
          .widgetList<Container>(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == '_StorySegments',
              ),
              matching: find.byType(Container),
            ),
          )
          .map((c) => (c.decoration as BoxDecoration).color == Colors.white)
          .toList();
      expect(lit(), [true, false, false]);
      await tester.drag(stories, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(lit(), [true, true, false]);
      await tester.drag(stories, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(lit(), [true, true, true]);
      // And back again, to the first.
      await tester.drag(stories, const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(lit(), [true, true, false]);
      await tester.drag(stories, const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(lit(), [true, false, false]);
    },
  );

  // The overview's lines are the events' headlines in the reader's language,
  // as the API writes them; a Latin-only key reduced every one of them to
  // nothing, so no line of a Hindi, Telugu or Odia overview was a link.
  for (final (code, language) in [
    ('hi', 'Hindi'),
    ('te', 'Telugu'),
    ('or', 'Odia'),
  ]) {
    final translated = SummaryPage.fromJson(
      jsonDecode(File('test/fixtures/day_$code.json').readAsStringSync())
          as Map<String, dynamic>,
    ).items.single;
    final lines = translated.overview
        .split('|')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    test('Every $language overview line finds the story it names', () {
      expect(lines, isNotEmpty);
      for (final line in lines) {
        expect(translated.eventForOverviewLine(line), isNotNull, reason: line);
      }
    });

    test('A $language line cut short still finds its story', () {
      final headline = translated.events.first.headline;
      final cut = headline.substring(0, (headline.length * 0.8).floor());
      expect(translated.eventForOverviewLine('$cut.'), 0);
    });

    test('Two different $language headlines are not taken for each other', () {
      expect(
        translated.eventForOverviewLine('कोई और खबर जो नहीं है यहाँ'),
        isNull,
      );
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/widgets/summary_parts.dart';

void main() {
  SummaryPeriod period(
    String kind,
    String start,
    String end, {
    bool complete = true,
  }) => SummaryPage.fromJson({
    'items': [
      {
        'kind': kind,
        'start': start,
        'end': end,
        'isComplete': complete,
        'overview': 'o',
        'stats': {
          'keyEvents': 1,
          'leaders': 2,
          'developing': 3,
          'storiesAnalysed': 400,
        },
        'events': [
          {
            'rank': 1,
            'eventId': 'e1',
            'headline': 'PM meets Trump',
            'summary': 's',
            'date': start,
            'source': 'NDTV',
            'url': 'https://u',
            'tags': ['Diplomacy', 'Delhi'],
            'leaders': [
              {'personId': 7, 'name': 'Narendra Modi', 'photoUrl': ''},
            ],
            'related': [
              {
                'eventId': 'e2',
                'headline': 'h',
                'summary': 's',
                'date': start,
                'source': 'x',
                'url': '',
                'rank': 3,
              },
            ],
          },
        ],
      },
    ],
    'nextBefore': '2026-09-21',
  }).items.single;

  test('a summary page reads from the API shape', () {
    final week = period('week', '2026-09-28', '2026-10-04', complete: false);
    expect(week.kind, SummaryKind.week);
    expect(week.stats.storiesAnalysed, 400);
    final event = week.events.single;
    expect(event.tags, ['Diplomacy', 'Delhi']);
    expect(
      event.leaders.single.photoUrl,
      isNull,
      reason: 'a blank photo is no photo',
    );
    expect(event.related.single.rank, 3);
  });

  test('periods are named the way a reader would say them', () {
    final now = DateTime(2026, 10, 1);
    expect(
      periodName(period('week', '2026-09-28', '2026-10-04'), now: now),
      'This Week',
    );
    expect(
      periodName(period('week', '2026-09-21', '2026-09-27'), now: now),
      'Last Week',
    );
    expect(
      periodName(period('week', '2026-09-14', '2026-09-20'), now: now),
      'The Week',
    );
    expect(
      periodName(period('day', '2026-10-01', '2026-10-01'), now: now),
      'Today',
    );
    expect(
      periodName(period('day', '2026-09-30', '2026-09-30'), now: now),
      'Yesterday',
    );
    expect(
      periodName(period('day', '2026-09-29', '2026-09-29'), now: now),
      'Tuesday',
    );
    expect(
      periodRange(period('week', '2026-09-28', '2026-10-04', complete: false)),
      '28 SEP – 4 OCT 2026 · SO FAR',
    );
  });
}

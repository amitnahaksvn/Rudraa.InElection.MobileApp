import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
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

  test('a week\'s dates are written once where they are the same', () {
    final now = DateTime(2026, 10, 21);
    // The week's first day: one date, not "19 OCT – 19 OCT".
    expect(
      periodRange(
        period('week', '2026-10-19', '2026-10-19', complete: false),
        now: now,
      ),
      '19 OCT',
    );
    expect(
      weekTitle(
        period('week', '2026-10-19', '2026-10-19', complete: false),
        now: now,
      ),
      'This Week · 19 Oct',
    );
    // The same month: named once.
    expect(
      weekTitle(
        period('week', '2026-10-19', '2026-10-20', complete: false),
        now: now,
      ),
      'This Week · 19 – 20 Oct',
    );
    expect(
      weekTitle(
        period('week', '2026-10-19', '2026-10-21', complete: false),
        now: now,
      ),
      'This Week · 19 Oct – Today',
    );
    expect(
      weekTitle(period('week', '2026-10-12', '2026-10-18'), now: now),
      'Last Week · 12 – 18 Oct',
    );
    expect(
      periodRange(period('week', '2026-10-12', '2026-10-18'), now: now),
      '12 – 18 OCT 2026',
    );
    // Months, and years, where they differ.
    expect(
      weekTitle(period('week', '2026-09-28', '2026-10-04'), now: now),
      'Week 40 · 28 Sep – 4 Oct',
    );
    expect(
      dayRange(DateTime(2025, 12, 29), DateTime(2026, 1, 4)),
      '29 Dec 2025 – 4 Jan 2026',
    );
  });

  test('periods are named the way a reader would say them', () {
    final now = DateTime(2026, 10, 1);
    expect(
      periodName(period('week', '2026-09-28', '2026-10-04'), now: now),
      'This Week',
    );
    // An in-progress "This Week" period's end is only the last day actually
    // updated through, which can trail behind today (e.g. no fresh data has
    // landed yet today) - it must still read as "This Week", not fall out
    // of the [start, end] range just because end hasn't caught up to today.
    expect(
      periodName(
        period('week', '2026-09-28', '2026-09-29', complete: false),
        now: now,
      ),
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
    // An in-progress week's end is whatever day the API last updated
    // through - "Today" only when that really is today; any other day
    // (including yesterday) shows as its own date, not a relative word, so
    // a reader always knows exactly which day the data is current through
    // (and never sees a future date, which is what the API used to send
    // for an in-progress week regardless of how much of it was filled in).
    expect(
      periodRange(
        period('week', '2026-09-28', '2026-10-01', complete: false),
        now: now,
      ),
      '28 SEP – TODAY',
    );
    expect(
      periodRange(
        period('week', '2026-09-28', '2026-09-30', complete: false),
        now: now,
      ),
      '28 – 30 SEP',
    );
    expect(
      periodRange(
        period('week', '2026-09-28', '2026-09-29', complete: false),
        now: now,
      ),
      '28 – 29 SEP',
    );
  });
}

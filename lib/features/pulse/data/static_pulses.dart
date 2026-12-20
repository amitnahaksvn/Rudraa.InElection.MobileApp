import 'pulse_event.dart';
import 'pulse_story.dart';

/// Pulses that live in the app itself, with no server record behind them.
///
/// Everything else on the Pulse page is the server's. A static Pulse is the
/// exception for an explainer whose facts do not change by the day: it is
/// merged into the listing locally, opens the same detail page and reader as
/// any other Pulse, and asks the network for nothing. Its id is a stable
/// slug, so a shared link keeps naming the same topic; the server simply has
/// no record of it yet.
abstract final class StaticPulses {
  static const String indianTrainsId = 'static-indian-trains-late';
  static const String mpSalaryId = 'static-mp-salary-benefits';

  static bool isStatic(String incidentId) =>
      incidentId == indianTrainsId || incidentId == mpSalaryId;

  /// Every static Pulse, in the order they join the listing.
  static const List<PulseEvent> events = [indianTrains, mpSalary];

  static const PulseEvent indianTrains = PulseEvent(
    incidentId: indianTrainsId,
    name: 'Why are Indian trains always late?',
    status: 'Ongoing',
    type: 'Explainer',
    tagline:
        'One late train is rarely one problem. It is a busy network, '
        'shared tracks and very little room to recover.',
    developments: 0,
    hasStory: true,
    details: {
      'static': true,
      'staticIcon': 'train',
      'venue': 'Indian Railways',
      'highlights': [
        {
          'icon': 'infra',
          'value': 'Shared tracks',
          'label': 'Passenger and freight trains use the same lines',
        },
        {
          'icon': 'target',
          'value': 'Priority first',
          'label': 'Premium trains are let through ahead of others',
        },
        {
          'icon': 'calendar',
          'value': 'Little slack',
          'label': 'Timetables leave little room to catch up',
        },
        {
          'icon': 'growth',
          'value': 'One delay spreads',
          'label': 'A late train can hold up the ones behind it',
        },
      ],
      'moments': [
        {
          'date': 'Step 1',
          'text':
              'A train leaves late, or is held for a crossing, a signal '
              'or a busy platform.',
        },
        {
          'date': 'Step 2',
          'text':
              'It reaches the next section after its slot, so the train '
              'behind it must slow down or wait.',
        },
        {
          'date': 'Step 3',
          'text':
              'At the next junction, a higher-priority train is let '
              'through first, and the wait grows.',
        },
        {
          'date': 'Step 4',
          'text':
              'The rake arrives late at its destination, so its next '
              'journey starts late too.',
        },
      ],
    },
  );

  /// The editorial pages for a static Pulse, or null where the id is not
  /// one of ours and the server should be asked instead.
  static PulseStory? storyFor(String incidentId) => switch (incidentId) {
    indianTrainsId => indianTrainsStory,
    mpSalaryId => mpSalaryStory,
    _ => null,
  };

  static final PulseStory indianTrainsStory = PulseStory.fromJson({
    'incidentId': indianTrainsId,
    'title': 'Why are Indian trains always late?',
    'cards': [
      {
        'template': 'editorial',
        'kicker': 'Transport · India · Explainer',
        'title': 'Why are Indian trains always late?',
        'paragraphs': [
          'They aren’t always late. But one slip travels far — the '
              'network has little room to recover.',
          // The last paragraph is the page's takeaway bar.
          'The delay travels farther than the train.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Congested tracks',
            'text': 'Busy routes run near capacity, leaving few empty slots.',
          },
          {
            'icon': 'flag',
            'title': 'Single lines',
            'text':
                'Opposite trains take turns; one late arrival delays '
                'the other.',
          },
          {
            'icon': 'bolt',
            'title': 'Signalling limits',
            'text':
                'Older signalling means longer safe gaps, so queues '
                'form faster.',
          },
          {
            'icon': 'target',
            'title': 'Priority trains go first',
            'text':
                'Premium and mail-express trains are usually given the '
                'path ahead of slower passenger and freight trains. That '
                'protects their timings, and passes the wait to others.',
          },
        ],
        'sources': ['Indian Railways', 'Ministry of Railways'],
      },
      {
        'template': 'impact',
        'kicker': 'The knock-on effect',
        'title': 'How one delay becomes many',
        'cause': {'label': 'One train', 'value': '6 min late', 'icon': 'clock'},
        'effect': {
          'label': 'Many trains',
          'value': 'slots shift',
          'icon': 'train',
        },
        'paragraphs': [
          'A railway is a chain of shared slots. Miss one, and the '
              'next ones shift.',
          // The last paragraph is the page's takeaway bar.
          'One missed slot can move a whole evening of trains.',
        ],
        'items': [
          {
            'icon': 'calendar',
            'title': 'Turnaround takes time',
            'text': 'A late rake makes the next departure late too.',
          },
          {
            'icon': 'doc',
            'title': 'Weather & incidents',
            'text': 'Fog or a signal failure queues everything behind.',
          },
          {
            'icon': 'doc',
            'title': 'Maintenance blocks',
            'text':
                'Tracks and signals need regular upkeep. The hours set '
                'aside for that work are necessary — and they are hours '
                'trains cannot use the line.',
          },
          {
            'icon': 'people',
            'title': 'Crowded platforms',
            'text': 'Longer boarding stretches every stop.',
          },
        ],
      },
      {
        'template': 'timeline',
        'kicker': 'Step by step',
        'title': 'How a delay cascades',
        'paragraphs': [
          'No single failure is needed. Small waits, added together on a '
              'busy line, do the work.',
        ],
        'items': [
          {
            'icon': 'done',
            'title': 'It starts small',
            'text':
                'A few minutes late|A train waits for a crossing train '
                'to clear.',
          },
          {
            'icon': 'done',
            'title': 'The slot is missed',
            'text':
                'The junction says wait|It arrives after its planned '
                'path — and holds up trains behind.',
          },
          {
            'icon': 'done',
            'title': 'Priority decides',
            'text':
                'Premium trains go first|The late train waits again, '
                'in steps.',
          },
          {
            'icon': 'upcoming',
            'title': 'It travels on',
            'text':
                'Next journey inherits it|The same rake carries it to '
                'another city.',
          },
        ],
        'action': 'end',
        'sources': ['Indian Railways', 'Ministry of Railways'],
      },
      {
        'template': 'impact',
        'kicker': 'Why it matters',
        'title': 'What would actually fix it?',
        'cause': {
          'label': 'The fix',
          'value': 'More spare room',
          'icon': 'fix',
        },
        'effect': {
          'label': 'The result',
          'value': 'delays absorbed',
          'icon': 'growth',
        },
        'paragraphs': [
          'Punctuality improves when the network gains spare room.',
          'Slack is not slowness. It is what stops a small delay '
              'becoming a large one.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Separate freight from passengers',
            'text': 'Freight corridors free slots where they are scarcest.',
          },
          {
            'icon': 'growth',
            'title': 'More lines, better signals',
            'text':
                'More track and automatic signalling, more trains '
                'an hour.',
          },
          {
            'icon': 'people',
            'title': 'Stations that clear faster',
            'text': 'Better crowd flow shortens every stop.',
          },
          {
            'icon': 'calendar',
            'title': 'Slack in the timetable',
            'text':
                'Recovery time looks like slowness on paper. In practice '
                'it is what stops a small delay becoming a large one.',
          },
        ],
        'sources': ['Indian Railways', 'Ministry of Railways'],
      },
    ],
  });

  /// What an MP is paid and provided, at the rates in force from
  /// 1 April 2023 (notified in March 2025). Figures are the official
  /// ones; the slides say what each amount is actually for.
  static const PulseEvent mpSalary = PulseEvent(
    incidentId: mpSalaryId,
    name: 'What does an MP actually get paid?',
    status: 'Ongoing',
    type: 'Explainer',
    tagline:
        'Salary is only the start: allowances, a Delhi home, travel, '
        'staff, pension — and one very common misunderstanding.',
    developments: 0,
    hasStory: true,
    details: {
      'static': true,
      'staticIcon': 'parliament',
      'venue': 'Parliament of India',
      'highlights': [
        {
          'icon': 'coins',
          'value': '₹1.24 lakh',
          'label': 'Monthly salary, from 1 April 2023',
        },
        {
          'icon': 'doc',
          'value': '₹2.86 lakh',
          'label': 'Salary plus monthly allowances, before perks',
        },
        {
          'icon': 'globe',
          'value': '34 flights',
          'label': 'Free domestic air journeys a year',
        },
        {
          'icon': 'calendar',
          'value': '₹31,000',
          'label': 'Monthly pension after leaving Parliament',
        },
      ],
      'moments': [
        {
          'date': 'The law',
          'text':
              'Article 106 lets Parliament set MPs’ pay by law, under '
              'the Salary, Allowances and Pension of Members of '
              'Parliament Act, 1954.',
        },
        {
          'date': 'Since 2018',
          'text':
              'Salary, daily allowance and pension are revised every '
              'five years, linked to inflation.',
        },
        {
          'date': '1 Apr 2023',
          'text':
              'The current rates took effect, notified in March 2025: '
              'salary rose from ₹1 lakh to ₹1.24 lakh a month.',
        },
        {
          'date': 'Not salary',
          'text':
              'MPLADS money is for constituency works recommended by '
              'the MP. It is not personal income.',
        },
      ],
    },
  );

  static final PulseStory mpSalaryStory = PulseStory.fromJson({
    'incidentId': mpSalaryId,
    'title': 'What does an MP actually get paid?',
    'cards': [
      {
        'template': 'numbers',
        'kicker': 'Parliament · India',
        'title': 'What an MP gets every month',
        'stat': {
          'value': '₹2.86 lakh',
          'label': 'salary + allowances, before perks',
        },
        'paragraphs': [
          'Not all of it is personal pay — some runs the office and '
              'pays the staff.',
        ],
        // A figure's note follows its label after a "|".
        'items': [
          {
            'title': '₹1.24 lakh',
            'text': 'Monthly salary|Personal pay — taxable',
          },
          {
            'title': '₹87,000',
            'text': 'Constituency allowance|For constituency work',
          },
          {
            'title': '₹75,000',
            'text': 'Office expenses|Staff ₹50k + stationery ₹25k',
          },
          {
            'title': '₹2,500',
            'text':
                'for each day on duty|Daily allowance — not part of '
                'the monthly total',
          },
        ],
        'sources': ['Rates from 1 Apr 2023', 'Notified Mar 2025'],
      },
      {
        'template': 'editorial',
        'kicker': 'Slide 2 · The salary itself',
        'title': '₹1.24 lakh a month — and MPs set it by law',
        'paragraphs': [
          'Salary is taxable like other income; daily and constituency '
              'allowances are treated differently.',
          'Article 106 lets Parliament fix its own members’ pay by law.',
        ],
        'items': [
          {
            'icon': 'doc',
            'title': 'The Act behind it',
            'text':
                'The Salary, Allowances and Pension of Members of '
                'Parliament Act, 1954.',
          },
          {
            'icon': 'calendar',
            'title': 'Attendance matters',
            'text':
                'The ₹2,500 daily allowance needs a signature in the '
                'register.',
          },
        ],
        'sources': ['Constitution of India, Article 106'],
      },
      {
        'template': 'impact',
        'kicker': 'Slide 3 · Home and travel',
        'title': 'A Delhi home, flights and a rail pass',
        'cause': {
          'label': 'Housing allowance',
          'value': '₹2 lakh a month',
          'icon': 'home',
        },
        'effect': {
          'label': 'Air journeys',
          'value': '34 a year',
          'icon': 'flight',
        },
        'paragraphs': [
          'Beyond cash, an MP is provided what the job needs in Delhi '
              'and on the move.',
          'The perks are the job’s tools — housing, travel, power, '
              'water and connectivity.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Rent-free housing in Delhi',
            'text':
                'Or ₹2,00,000 a month if official accommodation is '
                'not taken.',
          },
          {
            'icon': 'globe',
            'title': '34 air journeys a year',
            'text': 'Free domestic flights, spouse and companions included.',
          },
          {
            'icon': 'flag',
            'title': 'Free first-class rail travel',
            'text': 'An AC first-class pass, official and personal.',
          },
          {
            'icon': 'bolt',
            'title': 'Power, water, phone, internet',
            'text': '50,000 units and 4,000 kilolitres a year, provided.',
          },
        ],
      },
      {
        'template': 'impact',
        'kicker': 'Slide 4 · Health, staff and pension',
        'title': 'The benefits that outlast the term',
        'cause': {
          'label': 'Monthly pension',
          'value': '₹31,000',
          'icon': 'calendar',
        },
        'effect': {'label': 'Medical cover', 'value': 'CGHS', 'icon': 'health'},
        'paragraphs': [
          'Some facilities support the work itself. One continues '
              'long after the term ends.',
          'One term in Parliament earns a pension for life afterwards.',
        ],
        'items': [
          {
            'icon': 'people',
            'title': 'Staff are paid for',
            'text': 'Up to ₹50,000 a month, paid for staff — not kept.',
          },
          {
            'icon': 'handshake',
            'title': 'Medical care under CGHS',
            'text': 'MPs and their families are covered.',
          },
          {
            'icon': 'calendar',
            'title': 'Pension after one term',
            'text': '₹31,000 a month, plus ₹2,500 per year beyond five.',
          },
        ],
        'sources': [
          'Ministry of Parliamentary Affairs, March 2025 notifications',
        ],
      },
      {
        'template': 'editorial',
        'kicker': 'Slide 5 · The big misunderstanding',
        'title': '₹5 crore a year that is not the MP’s money',
        'paragraphs': [
          'Each MP can recommend constituency works worth ₹5 crore a '
              'year — roads, water, schools.',
          'The MP recommends; the MP does not receive it.',
        ],
        'items': [
          {
            'icon': 'target',
            'title': 'Why it matters',
            'text':
                'District authorities execute the works. The real '
                'question is whether they get built well.',
          },
        ],
        'sources': ['Ministry of Statistics and Programme Implementation'],
      },
      {
        'template': 'timeline',
        'kicker': 'Slide 6 · Awesome facts',
        'title': 'Four facts worth sharing',
        'paragraphs': [
          'The details most people have never been told, in one place.',
        ],
        'items': [
          {
            'icon': 'done',
            'title': 'The law',
            'text':
                'MPs vote on their own pay law|Article 106 gives '
                'Parliament that power.',
          },
          {
            'icon': 'done',
            'title': 'Since 2018',
            'text':
                'Inflation does the revising|Pay rises every five years '
                'with the Cost Inflation Index.',
          },
          {
            'icon': 'done',
            'title': 'Afterwards',
            'text':
                'One term earns a pension|₹31,000 a month, even after '
                'a single term.',
          },
          {
            'icon': 'upcoming',
            'title': 'Not salary',
            'text':
                'The staff money is not pay|₹50,000 of the monthly '
                'figure pays the staff.',
          },
        ],
        'action': 'end',
        'sources': [
          'Ministry of Parliamentary Affairs',
          'PRS Legislative Research',
        ],
      },
    ],
  });
}

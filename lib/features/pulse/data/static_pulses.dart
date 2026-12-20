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
          'They are not always late — but when one train slips, the '
              'network often has too little spare room to absorb it, so '
              'the delay travels.',
          'Most routes carry far more trains than they were built for, '
              'and passenger and freight trains share the same tracks. '
              'Every crossing, signal and crowded platform then matters '
              'more than it should.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Congested tracks',
            'text':
                'Busy sections run close to their capacity. When a line '
                'is nearly full, there is no empty slot for a late train '
                'to recover in.',
          },
          {
            'icon': 'flag',
            'title': 'Single lines and crossings',
            'text':
                'On a single-line section, trains in opposite directions '
                'must take turns. One late arrival can make the train '
                'waiting to cross late as well.',
          },
          {
            'icon': 'bolt',
            'title': 'Signalling limits',
            'text':
                'Signals keep a safe gap between trains. Older signalling '
                'means longer gaps, so fewer trains can use a section in '
                'an hour — and a queue forms faster.',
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
        'paragraphs': [
          'A railway is a chain of shared slots: track sections, '
              'platforms, locomotives and rakes. Miss one slot and the '
              'next ones shift.',
        ],
        'items': [
          {
            'icon': 'calendar',
            'title': 'Turnaround takes time',
            'text':
                'A rake must be cleaned, checked and readied before its '
                'next run. A late arrival leaves less time, so the next '
                'departure can start late too.',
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
            'icon': 'globe',
            'title': 'Weather and incidents',
            'text':
                'Fog, heavy rain, a signal failure or an incident on the '
                'line slows everything behind it. On a full network, '
                'there is nowhere for that queue to go.',
          },
          {
            'icon': 'people',
            'title': 'Crowded platforms',
            'text':
                'Longer boarding and alighting stretches the stop beyond '
                'its scheduled minutes, a little at every station.',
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
                'A train departs a few minutes late, or waits for a '
                'crossing train to clear the section.',
          },
          {
            'icon': 'done',
            'title': 'The slot is missed',
            'text':
                'It reaches the next junction after its planned path, '
                'so it waits for a gap — and holds up trains behind it.',
          },
          {
            'icon': 'done',
            'title': 'Priority decides',
            'text':
                'A premium train is let through first. The late train '
                'waits again, and its delay grows in steps.',
          },
          {
            'icon': 'upcoming',
            'title': 'The next journey inherits it',
            'text':
                'The same rake and crew turn around for another service, '
                'carrying the delay into a different route and city.',
          },
        ],
        'action': 'end',
      },
      {
        'template': 'impact',
        'kicker': 'Why it matters',
        'title': 'What would actually fix it?',
        'paragraphs': [
          'Punctuality improves when the network gains spare room — '
              'more track, better signals and timetables with honest '
              'recovery time built in.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Separate freight from passengers',
            'text':
                'Dedicated freight corridors take goods trains off '
                'passenger lines, freeing slots where they are scarcest.',
          },
          {
            'icon': 'growth',
            'title': 'More lines, better signals',
            'text':
                'Doubling and tripling busy sections, with automatic '
                'signalling, lets more trains run safely in the same hour.',
          },
          {
            'icon': 'people',
            'title': 'Stations that clear faster',
            'text':
                'More platforms, wider footbridges and better crowd flow '
                'shorten every stop, a little at a time.',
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
        'kicker': 'Parliament · India · Explainer',
        'title': 'The monthly package, in one slide',
        'stat': {'value': '₹2.86 lakh', 'label': 'a month, before perks'},
        'paragraphs': [
          'That headline figure is salary plus allowances, at the rates '
              'in force from 1 April 2023. Not all of it is pay: some of '
              'it runs the office and pays the staff.',
        ],
        'items': [
          {'title': '₹1.24 lakh', 'text': 'Monthly salary'},
          {'title': '₹87,000', 'text': 'Constituency allowance'},
          {
            'title': '₹75,000',
            'text':
                'Office expenses: ₹50,000 for staff, ₹25,000 for '
                'stationery and postage',
          },
          {
            'title': '₹2,500',
            'text': 'Daily allowance for each day on parliamentary duty',
          },
        ],
        'sources': [
          'Ministry of Parliamentary Affairs, March 2025 notifications',
        ],
      },
      {
        'template': 'editorial',
        'kicker': 'Slide 2 · The salary itself',
        'title': '₹1.24 lakh a month — and MPs set it by law',
        'paragraphs': [
          'An MP’s salary is ₹1,24,000 a month. It is taxable like other '
              'income; the daily and constituency allowances are treated '
              'differently under tax law.',
          'The unusual part: Article 106 of the Constitution lets '
              'Parliament fix its own members’ pay by law. Since 2018 '
              'that pay is revised every five years with inflation, '
              'instead of by a fresh vote each time.',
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
                'The ₹2,500 daily allowance is for days of duty — '
                'sittings and committee meetings — and the member must '
                'sign the register.',
          },
        ],
        'sources': ['Constitution of India, Article 106'],
      },
      {
        'template': 'impact',
        'kicker': 'Slide 3 · Home and travel',
        'title': 'A Delhi home, flights and a rail pass',
        'paragraphs': [
          'Beyond cash, an MP is provided what the job needs in Delhi '
              'and on the move between the capital and the constituency.',
        ],
        'items': [
          {
            'icon': 'infra',
            'title': 'Rent-free housing in Delhi',
            'text':
                'A flat or bungalow depending on seniority and '
                'availability — or a housing allowance of ₹2,00,000 a '
                'month if official accommodation is not taken.',
          },
          {
            'icon': 'globe',
            'title': '34 air journeys a year',
            'text':
                'Free domestic flights, which can also be used by the '
                'MP’s spouse and companions.',
          },
          {
            'icon': 'flag',
            'title': 'Free first-class rail travel',
            'text':
                'A non-transferable pass for AC first class or '
                'executive class, for official and personal travel.',
          },
          {
            'icon': 'bolt',
            'title': 'Power, water, phone, internet',
            'text':
                'Free electricity and water up to set annual limits — '
                '50,000 units and 4,000 kilolitres — with telephone and '
                'internet facilities provided.',
          },
        ],
      },
      {
        'template': 'impact',
        'kicker': 'Slide 4 · Health, staff and pension',
        'title': 'The benefits that outlast the term',
        'paragraphs': [
          'Some facilities support the work itself. One of them — the '
              'pension — continues long after the term ends.',
        ],
        'items': [
          {
            'icon': 'people',
            'title': 'Staff are paid for',
            'text':
                'Up to ₹50,000 a month of the office allowance goes to '
                'secretarial staff the MP engages. It is paid for staff, '
                'not kept as income.',
          },
          {
            'icon': 'handshake',
            'title': 'Medical care under CGHS',
            'text':
                'MPs and their families are covered by the Central '
                'Government Health Scheme.',
          },
          {
            'icon': 'calendar',
            'title': 'Pension after one term',
            'text':
                'A former MP receives ₹31,000 a month, plus ₹2,500 a '
                'month for every year of service beyond five years.',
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
          'Under MPLADS, each MP can recommend development works worth '
              '₹5 crore a year in the constituency — roads, water, '
              'schools and other durable community assets.',
          'The money is released to district authorities, who execute '
              'the works. The MP recommends; the MP does not receive it. '
              'It has stood at ₹5 crore a year since 2011–12.',
        ],
        'items': [
          {
            'icon': 'target',
            'title': 'Why it matters',
            'text':
                'Counting MPLADS as an MP’s income makes the package '
                'look far larger than it is — and hides the real '
                'question: whether the works get built well.',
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
            'title': 'MPs vote on their own pay law',
            'text':
                'Article 106 gives Parliament that power — which is why '
                'pay revisions are always politically sensitive.',
          },
          {
            'icon': 'done',
            'title': 'Inflation does the revising now',
            'text':
                'Since 2018, salary, daily allowance and pension rise '
                'every five years with the Cost Inflation Index.',
          },
          {
            'icon': 'done',
            'title': 'One term earns a pension',
            'text':
                'Even a single term in Parliament brings a monthly '
                'pension of ₹31,000 afterwards.',
          },
          {
            'icon': 'upcoming',
            'title': 'The staff money is not salary',
            'text':
                'Of the ₹2.86 lakh monthly figure, ₹50,000 is for staff '
                'and the rest of the allowances run the constituency '
                'office.',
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

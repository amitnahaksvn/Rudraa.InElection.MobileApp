import 'pulse_event.dart';

// What a Pulse topic's pages say where its record says nothing: what Question
// Hour is, how a pilgrim reaches Nashik, what remains unresolved in a war.
//
// It stands in the app until the server carries it. A record that has
// `details.briefing.<section>` replaces that section, with no app update:
//   {"briefing": {"visitor": [
//     {"icon": "train", "title": "Travel", "text": "…", "detail": "…",
//      "image": "https://…", "points": ["…"], "url": "https://…"}]}}
//
// The Budget's figures are the Union Budget 2026-27 papers', as set out by PRS
// Legislative Research; the census figures are those of 2011 and 2001. The
// figures of the conflicts are the UN agencies', each with its date. No
// date, result, agreement or quotation is made up here: where one is not known
// the page says it is awaited.

/// One item of a briefing page; tapped, it opens with all it has.
class BriefItem {
  /// A name in the page's icon table.
  final String icon;
  final String title, text;

  /// The longer words, shown once it is opened.
  final String? detail;

  /// An address, or an asset.
  final String? image;
  final List<String> points;

  /// An official site it leads to.
  final String? url;

  /// The words that mark a story as being about it.
  final String? about;

  const BriefItem(
    this.icon,
    this.title,
    this.text, {
    this.detail,
    this.image,
    this.points = const [],
    this.url,
    this.about,
  });

  factory BriefItem.fromJson(Map<dynamic, dynamic> json) {
    String? words(String key) => switch (json[key]) {
      final String s when s.trim().isNotEmpty => s.replaceAll('\n', ' ').trim(),
      _ => null,
    };
    return BriefItem(
      words('icon') ?? 'star',
      words('title') ?? words('label') ?? words('name') ?? '',
      words('text') ?? words('sub') ?? words('role') ?? '',
      detail: words('detail') ?? words('more'),
      image: words('image'),
      url: words('url'),
      about: words('about'),
      points: [
        if (json['points'] case final List<dynamic> raw)
          for (final p in raw)
            if (p is Map && p['text'] != null)
              '${p['text']}'
            else if (p is String)
              p,
      ],
    );
  }
}

/// The sections of one topic's pages, by name.
class EventBriefing {
  final Map<String, List<BriefItem>> _sections;
  const EventBriefing(this._sections);

  List<BriefItem> call(String section) => _sections[section] ?? const [];

  /// The words of a section that is one line, such as "since".
  String? line(String section) => _sections[section]?.firstOrNull?.title;

  static bool isCensus(PulseEvent event) =>
      event.type == 'Census' || event.name.toLowerCase().contains('census');

  /// The record's own sections, then this topic's, then its type's.
  static EventBriefing of(PulseEvent event) => EventBriefing({
    ...?_types[isCensus(event) ? 'Census' : event.type],
    ...?_topics[event.incidentId],
    if (event.details['briefing'] case final Map<dynamic, dynamic> given)
      for (final entry in given.entries)
        if (entry.value case final List<dynamic> raw when raw.isNotEmpty)
          '${entry.key}': [
            for (final item in raw)
              if (item is Map) BriefItem.fromJson(item),
          ],
  });
}

/// The photographs shipped for these pages, and whose they are. A picture is
/// shown with its credit when its card is opened.
const Map<String, String> briefingCredits = {
  _gavel: 'Joe Gratz, CC0',
  _coins: 'Kevin Schneider, CC0',
  _mic: 'European Parliament, CC BY 2.0',
  _docs: 'Pedemann, CC BY-SA 3.0',
  _tanker: 'Jon DiNisio, CC BY-SA 4.0',
  _ball: 'Acabashi, CC BY-SA 4.0',
  _bat: 'Acabashi, CC BY-SA 4.0',
  _nashik: 'Rohit R Nashik via Temple City Nashik, CC BY-SA 4.0',
  _snan: 'Rohit R Nashik via Temple City Nashik, CC BY-SA 4.0',
  _bath: 'Shubhamkindia, CC BY-SA 4.0',
  _ottawa: 'xiquinhosilva, CC BY 2.0',
  _toronto: 'Wladyslaw / Niabot, CC BY 3.0',
  _carney: 'Bryan Berlin, CC BY-SA 4.0',
  _aid: 'heb / Wikimedia Commons, CC BY-SA 3.0',
  _chamber: 'Government of India, GODL-India',
  _stadium: 'A Cricket Premi, CC BY-SA 4.0',
  _steth: 'Jacek Halicki, CC BY-SA 4.0',
  _shop: 'Timothy A. Gonsalves, CC BY-SA 4.0',
  _calc: 'Anton Ehrola, CC BY-SA 4.0',
  _books: 'বনশ্ৰী শৰ্মা, CC0',
  _paddy: 'Uma Suresh97, CC BY-SA 4.0',
  _houses: 'TRIZAL.B, CC BY-SA 4.0',
  _towers: 'iMahesh, CC BY-SA 4.0',
  _viaduct: 'Kool Nerd 123, CC BY-SA 4.0',
  _laptop: 'Shixart1985, CC BY 2.0',
};

const _gavel = 'assets/pulse/photo_gavel.jpg';
const _coins = 'assets/pulse/photo_coins.jpg';
const _mic = 'assets/pulse/photo_mic.jpg';
const _docs = 'assets/pulse/photo_docs.jpg';
const _tanker = 'assets/pulse/photo_tanker.jpg';
const _ball = 'assets/pulse/photo_ball.jpg';
const _bat = 'assets/pulse/photo_bat.jpg';
const _nashik = 'assets/pulse/photo_nashik.jpg';
const _snan = 'assets/pulse/photo_snan.jpg';
const _bath = 'assets/pulse/photo_bath.jpg';
const _ottawa = 'assets/pulse/photo_ottawa.jpg';
const _toronto = 'assets/pulse/photo_toronto.jpg';
const _carney = 'assets/pulse/photo_carney.jpg';
const _aid = 'assets/pulse/photo_aid.jpg';
const _chamber = 'assets/pulse/photo_chamber.jpg';
const _stadium = 'assets/pulse/photo_stadium.jpg';
const _steth = 'assets/pulse/photo_steth.jpg';
const _shop = 'assets/pulse/photo_shop.jpg';
const _calc = 'assets/pulse/photo_calc.jpg';
const _books = 'assets/pulse/photo_books.jpg';
const _paddy = 'assets/pulse/photo_paddy.jpg';
const _houses = 'assets/pulse/photo_houses.jpg';
const _towers = 'assets/pulse/photo_towers.jpg';
const _viaduct = 'assets/pulse/photo_viaduct.jpg';
const _laptop = 'assets/pulse/photo_laptop.jpg';

const _server = 'https://civiximages.blob.core.windows.net/images/PulsePage';
const _trade = '$_server/focus-trade.jpg';
const _energy = '$_server/focus-energy.jpg';
const _growth = '$_server/focus-growth.jpg';
const _globe = '$_server/focus-globe-hands.jpg';

/// An IPL side: its short name, its full name, its crest, and the words its
/// stories are found by. The crests are drawn for the app from game-icons.net
/// emblems (Lorc and Delapouite, CC BY 3.0); they are not the teams' logos.
const iplTeams = <BriefItem>[
  BriefItem(
    'shield',
    'CSK',
    'Chennai Super Kings',
    image: 'assets/pulse/crest_csk.png',
    about: 'CSK|Chennai Super|Dhoni',
  ),
  BriefItem(
    'shield',
    'MI',
    'Mumbai Indians',
    image: 'assets/pulse/crest_mi.png',
    about: r'\bMI\b|Mumbai Indians',
  ),
  BriefItem(
    'shield',
    'RCB',
    'Royal Challengers Bengaluru',
    image: 'assets/pulse/crest_rcb.png',
    about: 'RCB|Royal Challengers',
  ),
  BriefItem(
    'shield',
    'KKR',
    'Kolkata Knight Riders',
    image: 'assets/pulse/crest_kkr.png',
    about: 'KKR|Knight Riders',
  ),
  BriefItem(
    'shield',
    'DC',
    'Delhi Capitals',
    image: 'assets/pulse/crest_dc.png',
    about: 'Delhi Capitals|Capitals',
  ),
  BriefItem(
    'shield',
    'RR',
    'Rajasthan Royals',
    image: 'assets/pulse/crest_rr.png',
    about: r'\bRR\b|Rajasthan Royals',
  ),
  BriefItem(
    'shield',
    'SRH',
    'Sunrisers Hyderabad',
    image: 'assets/pulse/crest_srh.png',
    about: 'SRH|Sunrisers',
  ),
  BriefItem(
    'shield',
    'PBKS',
    'Punjab Kings',
    image: 'assets/pulse/crest_pbks.png',
    about: 'PBKS|Punjab Kings',
  ),
  BriefItem(
    'shield',
    'GT',
    'Gujarat Titans',
    image: 'assets/pulse/crest_gt.png',
    about: r'\bGT\b|Gujarat Titans',
  ),
  BriefItem(
    'shield',
    'LSG',
    'Lucknow Super Giants',
    image: 'assets/pulse/crest_lsg.png',
    about: 'LSG|Lucknow Super',
  ),
];

/// What holds for any topic of a type.
const _types = <String, Map<String, List<BriefItem>>>{
  'ParliamentSession': {
    'match': [
      BriefItem(
        '',
        'parliament|sabha|session|\\bbills?\\b|FCRA|delimitation|speaker',
        '',
      ),
    ],
    'business': [
      BriefItem(
        'question',
        'Question Hour',
        'Members question ministers in the first hour, from 11 am.',
        detail:
            'The Lok Sabha normally opens with Question Hour, from 11 am to noon. Ministers answer the listed questions, and members may ask follow-ups.',
        about: 'question hour|question',
      ),
      BriefItem(
        'doc',
        'Legislative Business',
        'Consideration of government and private members’ bills.',
        detail:
            'Bills are introduced, debated and voted on. A Money Bill can be introduced only in the Lok Sabha.',
        about: r'\bbills?\b|amendment|legislat',
      ),
      BriefItem(
        'people',
        'Discussions',
        'Debates on key policy and current issues.',
        detail:
            'In Zero Hour, after Question Hour, members raise urgent matters. Longer debates are held on notice given in advance.',
        about: 'debate|discuss|opposition|protest',
      ),
    ],
    'business2': [
      BriefItem(
        'forum',
        'Zero Hour',
        'The Upper House opens with urgent matters, from 11 am.',
        detail:
            'In the Rajya Sabha, Zero Hour comes first. Members raise matters of public importance with the Chairman’s permission.',
        about: 'zero hour|rajya sabha',
      ),
      BriefItem(
        'question',
        'Question Hour',
        'Ministers answer members’ questions from noon.',
        detail:
            'The Rajya Sabha holds Question Hour from noon to 1 pm, after Zero Hour.',
        about: 'question hour|question',
      ),
      BriefItem(
        'doc',
        'Legislative Business',
        'Bills passed by the Lok Sabha come here, and may also begin here.',
        detail:
            'The Rajya Sabha can amend or reject ordinary bills. A Money Bill it can only discuss, and must return within 14 days.',
        about: r'\bbills?\b|amendment|legislat',
      ),
    ],
    'roadmap': [
      BriefItem('calendar', 'Opening', ''),
      BriefItem('people', 'Sittings', ''),
      BriefItem('check', 'Conclusion', ''),
    ],
    'bills': [
      BriefItem(
        'doc',
        'Proposed legislation',
        'New bills expected to be taken up during the session.',
        detail:
            'The government lists the bills it means to bring before the session opens. Each is introduced in one House first.',
        image: _gavel,
        about: r'introduc|new bill|\bbills?\b.*(list|table)|reforms? bill',
      ),
      BriefItem(
        'folder',
        'Pending bills',
        'Bills already under consideration in Parliament.',
        detail:
            'A bill can wait for debate, for the other House, or for the report of a committee it was sent to.',
        image: _docs,
        about: r'committee|pending|FCRA',
      ),
      BriefItem(
        'mic',
        'Key issues',
        'Major policy areas likely to be discussed and debated.',
        image: _mic,
        about: 'opposition|debate|protest|demand|discuss',
      ),
    ],
    'debates': [
      BriefItem(
        'question',
        'Questions to ministers',
        'Members ask how the government is acting, and why.',
        detail:
            'Starred questions are answered aloud and may be followed up. Unstarred ones are answered in writing.',
        image: _mic,
        about: 'question|reply|minister',
      ),
      BriefItem(
        'forum',
        'Urgent matters',
        'Raised in Zero Hour, with the Chair’s permission.',
        detail:
            'Zero Hour is not in the rule book. It grew out of practice, and lets members raise a matter without long notice.',
        image: _chamber,
        about: 'zero hour|adjourn|uproar|protest',
      ),
      BriefItem(
        'people',
        'Debates on policy',
        'Longer discussions of national issues, on notice.',
        detail:
            'Some end in a vote, others only in a minister’s reply. The time is shared between parties by their strength.',
        image: _gavel,
        about: 'debate|discuss|opposition',
      ),
    ],
    'status': [
      BriefItem(
        'doc',
        'Introduced',
        '',
        detail: 'Bills formally tabled in either House.',
        about: 'introduc|table',
      ),
      BriefItem(
        'refresh',
        'Under consideration',
        '',
        detail: 'Bills being debated, or studied by a committee.',
        about: 'committee|consider|debate',
      ),
      BriefItem(
        'check',
        'Passed',
        '',
        detail: 'Bills approved by one or both Houses.',
        about: r'\bpass(es|ed)?\b|cleared|approv',
      ),
    ],
    'tracker': [
      BriefItem(
        'doc',
        'Introduced',
        'Bills formally tabled in either House.',
        about: 'introduc|table',
      ),
      BriefItem(
        'people',
        'Debated',
        'Bills discussed by members in the House.',
        about: 'debate|discuss',
      ),
      BriefItem(
        'check',
        'Passed',
        'Bills approved by one or both Houses.',
        about: r'\bpass(es|ed)?\b|cleared|approv',
      ),
      BriefItem(
        'hourglass',
        'Not yet decided',
        'Final status awaited.',
        about: 'committee|pending|await|seek',
      ),
    ],
    'process': [
      BriefItem('doc', 'Introduced', 'Bill is tabled in a House.'),
      BriefItem(
        'people',
        'House approval',
        'Examined and passed in both Houses.',
      ),
      BriefItem('institution', 'Assent', 'The President signs it into law.'),
    ],
    'howTo': [
      BriefItem(
        'doc',
        'How a bill becomes law',
        'Three readings in each House, then the President’s assent.',
        detail:
            'A bill becomes law only when both Houses have passed it and the President has given assent.',
        points: [
          'First reading: the bill is introduced',
          'Committee: it may be sent to members for closer study',
          'Second reading: debated, clause by clause',
          'Third reading: the House votes on the whole bill',
          'The other House goes through the same steps',
          'The President gives assent, and it becomes an Act',
        ],
        image: _chamber,
      ),
    ],
    'records': [
      BriefItem(
        'doc',
        'Official Records',
        'Session schedules, notices and lists of business.',
        detail:
            'Parliament publishes the list of business, the text of bills, questions and debates on its own site.',
        url: 'https://sansad.in',
      ),
    ],
  },
  'UnionBudget': {
    'match': [
      BriefItem('', 'budget|fiscal|tax|sitharaman|finance|capex|deficit', ''),
    ],
    'roadmap': [
      BriefItem('doc', 'Presentation', ''),
      BriefItem('people', 'Debate', ''),
      BriefItem('check', 'Approval', ''),
    ],
    'howTo': [
      BriefItem(
        'coins',
        'How the Budget becomes law',
        'From the speech to Parliament’s vote.',
        points: [
          'The Finance Minister presents the Budget in the Lok Sabha',
          'Both Houses hold a general discussion',
          'Committees study what each ministry has asked for',
          'The Lok Sabha votes on the demands for grants',
          'Parliament passes the Appropriation Bill and the Finance Bill',
        ],
        image: _chamber,
      ),
    ],
    // The Centre's accounts in ₹ lakh crore, "receipts other than borrowings |
    // total spending", from Budget at a Glance 2026-27 (by PRS). A year with no
    // figures is drawn as awaited.
    'years': [
      BriefItem('', '2024–25', '30.8|46.5', detail: 'Actual'),
      BriefItem('', '2025–26', '34.1|49.6', detail: 'Revised'),
      BriefItem('', '2026–27', '36.5|53.5', detail: 'Budget'),
      BriefItem('', '2027–28', ''),
    ],
    'numbers': [
      BriefItem(
        'coins',
        'Receipts',
        '',
        detail:
            'What the Centre takes in from taxes, dividends and sales of its assets, leaving out what it borrows. For 2026–27 it was put at ₹36.5 lakh crore.',
        about: 'receipt|revenue|collection|GST|tax',
      ),
      BriefItem(
        'layers',
        'Expenditure',
        '',
        detail:
            'Everything the Centre plans to spend. For 2026–27 it was put at ₹53.5 lakh crore.',
        about: 'spending|expenditure|capex|capital|subsid',
      ),
      BriefItem(
        'balance',
        'Fiscal deficit',
        '',
        detail:
            'The gap the Centre has to borrow for. For 2026–27 it was put at 4.3% of GDP, about ₹17 lakh crore.',
        about: 'deficit|borrow|debt',
      ),
    ],
    'deficit': [
      BriefItem(
        'info',
        'What is the fiscal deficit?',
        'The gap between what the government spends and what it takes in, leaving out borrowings.',
        points: [
          'It is given as a share of GDP, so that years can be compared',
          '2024–25: 4.8% of GDP',
          '2025–26: 4.4% (revised)',
          '2026–27: 4.3% (Budget target)',
        ],
        about: 'deficit|borrow|debt',
      ),
    ],
    'personal': [
      BriefItem(
        'coins',
        'Income tax slabs',
        '',
        detail:
            'The rates for each band of income. The 2026–27 Budget left them unchanged.',
        image: _calc,
        about: 'income tax|slab|direct tax|taxpayer|salar',
      ),
      BriefItem(
        'doc',
        'Deductions',
        '',
        detail:
            'What can be taken off income before tax, such as the standard deduction for salaries and pensions.',
        image: _docs,
        about: 'deduction|exempt|housing|pension|insurance',
      ),
      BriefItem(
        'coins',
        'Indirect taxes',
        '',
        detail:
            'The taxes inside prices. GST rates are decided by the GST Council, not in the Budget; customs duties are set in it.',
        image: _shop,
        about: 'GST|customs|duty|price|excise|gold',
      ),
    ],
    'business': [
      BriefItem(
        'institution',
        'Corporate tax',
        '',
        detail:
            'The tax on company profits. In the 2026–27 Budget the minimum alternate tax was cut from 15% to 14%.',
        image: _towers,
        about: 'corporate|company|companies|MAT|industry|CII',
      ),
      BriefItem(
        'growth',
        'Capital gains & STT',
        '',
        detail:
            'Taxes on selling assets and on market trades. The 2026–27 Budget raised the securities transaction tax on futures and options.',
        image: _laptop,
        about: 'capital gain|securities|STT|market|investor',
      ),
      BriefItem(
        'ship',
        'Customs duty',
        '',
        detail: 'The tax on goods brought into the country.',
        image: _trade,
        about: 'customs|import|export|duty|tariff',
      ),
    ],
    'wallet': [
      BriefItem(
        'wallet',
        'What could change for you',
        'Tax changes, if any, will be known only after the Budget is presented.',
        points: [
          'Income tax: what is left of your salary or pension',
          'Customs duties: the price of imported goods',
          'Subsidies and schemes: who is covered, and for how much',
        ],
        about: 'tax|price|duty|taxpayer|relief',
      ),
    ],
    'sectors': [
      BriefItem(
        'infra',
        'Infrastructure',
        '',
        detail:
            'In 2026–27: ₹3.1 lakh crore for road transport and highways, and ₹2.8 lakh crore for the railways.',
        image: _viaduct,
        about: 'infrastructure|road|rail|highway|capex|capital spending',
      ),
      BriefItem(
        'medical',
        'Health',
        '',
        detail:
            'In 2026–27: ₹1.07 lakh crore for the Ministry of Health and Family Welfare.',
        image: _steth,
        about: 'health|hospital|medic|pharma',
      ),
      BriefItem(
        'book',
        'Education',
        '',
        detail: 'In 2026–27: ₹1.39 lakh crore for the Ministry of Education.',
        image: _books,
        about: 'education|school|universit|skill',
      ),
      BriefItem(
        'leaf',
        'Agriculture',
        '',
        detail:
            'In 2026–27: ₹1.41 lakh crore for the Ministry of Agriculture and Farmers’ Welfare.',
        image: _paddy,
        about: 'agri|farm|fertili|crop|kisan',
      ),
    ],
    'announcements': [
      BriefItem(
        'campaign',
        'Key announcements',
        'New schemes and initiatives will be known after the Budget speech.',
        about: 'announce|scheme|propos|plan|expected',
      ),
    ],
    'records': [
      BriefItem(
        'folder',
        'Official budget documents',
        'The Budget speech, documents and past Budgets.',
        detail:
            'The Finance Ministry publishes every Budget paper on its own site as soon as the speech ends.',
        url: 'https://www.indiabudget.gov.in',
      ),
    ],
    'milestones': [
      BriefItem('mic', 'Budget speech', ''),
      BriefItem('people', 'Parliamentary discussion', ''),
    ],
  },
  // A census is tagged Briefing; it is known by its name.
  'Census': {
    'match': [BriefItem('', 'census|caste|enumerat|population|count', '')],
    'roadmap': [
      BriefItem('checklist', 'Houselisting', ''),
      BriefItem('people', 'Population count', ''),
      BriefItem('growth', 'Data release', ''),
    ],
    'howTo': [
      BriefItem(
        'checklist',
        'How a census is done',
        'Two rounds of visits, then the results.',
        points: [
          'Houses are listed, with their facilities',
          'Every person is counted, in a second round',
          'The answers are checked and put together',
          'The results are published, table by table',
        ],
        image: _houses,
      ),
    ],
    'steps': [
      BriefItem(
        'home',
        'Houselisting',
        'Listing of all households, and of housing details.',
        detail:
            'Enumerators note what each home is built of, and whether it has water, a toilet, electricity and fuel for cooking.',
        image: _houses,
        about: 'house.?list|housing|household',
      ),
      BriefItem(
        'people',
        'Population enumeration',
        'Information is collected on each person in the household.',
        detail:
            'Households can also fill in their own details online before the visit. Caste is recorded for everyone this time.',
        about: 'enumerat|caste|self-enum|count',
      ),
      BriefItem(
        'growth',
        'Publication of results',
        'Processing and release of census data.',
        detail:
            'Totals come first, and detailed tables follow over months. No release date has been announced.',
        image: _laptop,
        about: 'result|data|release|publish',
      ),
    ],
    'collected': [
      BriefItem(
        'checklist',
        'What information is collected?',
        'Details of the household, and basic facts about everyone who usually lives in it.',
        points: [
          'Name, age, sex and marital status',
          'Religion, caste and mother tongue',
          'Schooling and literacy',
          'Work, and travel to work',
          'Place of birth, and moves from one place to another',
        ],
      ),
    ],
    // Text: the last census. Detail: the one before it.
    'figures': [
      BriefItem(
        'people',
        'Population',
        '121.1 crore',
        detail: '2001: 102.9 crore. It grew by 17.7% in ten years.',
        about: 'population',
      ),
      BriefItem(
        'home',
        'Households',
        '24.9 crore',
        detail: 'Counted in the 2011 Census.',
        about: 'household|house',
      ),
      BriefItem(
        'book',
        'Literacy',
        '73%',
        detail:
            '2001: 64.8%. The share of people aged seven and above who can read and write.',
        about: 'litera|school|education',
      ),
    ],
    'lastYear': [BriefItem('', '2011', '')],
    'explore': [
      BriefItem(
        'people',
        'Age',
        'Population by age groups.',
        detail:
            'Age tables show how many children need schools, how many people can work, and how many are older.',
        url: 'https://censusindia.gov.in',
      ),
      BriefItem(
        'home',
        'Household characteristics',
        'Household types and living arrangements.',
        detail:
            'What homes are made of, and what they have: water, toilets, power, fuel, phones and vehicles.',
        url: 'https://censusindia.gov.in',
      ),
      BriefItem(
        'layers',
        'State-wise data',
        'Census data and profiles by state/UT.',
        detail:
            'In 2011 Uttar Pradesh had the most people, 19.98 crore. India had 943 women for every 1,000 men.',
        url: 'https://censusindia.gov.in',
      ),
    ],
    'photo': [BriefItem('', 'Homes in a growing city', '', image: _towers)],
    'uses': [
      BriefItem(
        'checklist',
        'Public planning',
        'Helps plan on evidence, and share out resources.',
        detail:
            'Funds are shared between states and districts using population figures. Seats in legislatures are drawn on them too.',
        about: 'delimitation|seat|fund|plan',
      ),
      BriefItem(
        'medical',
        'Schools & healthcare',
        'Shows where schools and hospitals are needed.',
        about: 'school|teacher|health|hospital',
      ),
      BriefItem(
        'home',
        'Housing & services',
        'Informs housing, water, power and city services.',
        about: 'hous|water|city|municipal',
      ),
      BriefItem(
        'layers',
        'Research & policy',
        'Gives reliable data for study and policy-making.',
        about: 'caste|OBC|quota|policy|data',
      ),
    ],
    'guidance': [
      BriefItem(
        'link',
        'Official Census guidance',
        'Visit the Census of India site for verified information and updates.',
        image: _docs,
        url: 'https://censusindia.gov.in',
      ),
    ],
    'privacy': [
      BriefItem('', 'Answers are confidential under the Census Act, 1948.', ''),
    ],
    'milestones': [
      BriefItem('home', 'Houselisting', ''),
      BriefItem('people', 'Enumeration', ''),
      BriefItem('growth', 'Results', ''),
    ],
  },
  'Conflict': {
    'cover': [
      BriefItem(
        'people',
        'Civilian Impacts',
        'Displacement, disrupted services and pressure on communities.',
      ),
      BriefItem(
        'handshake',
        'Diplomacy Highlights',
        'Ongoing international efforts to reduce tensions and support a lasting resolution.',
      ),
    ],
    'impact': [
      BriefItem(
        'people',
        'Displacement',
        'Many people have been forced to leave their homes.',
        about: 'refugee|displac|flee|evacuat',
      ),
      BriefItem(
        'medical',
        'Essential Services',
        'Ongoing pressure on housing, healthcare and daily services.',
        about: 'power|hospital|water|heating|homes',
      ),
      BriefItem(
        'box',
        'Aid Access',
        'Humanitarian support is reaching affected communities, with ongoing needs.',
        image: _aid,
        about: r'\baid\b|humanitarian|relief|UN\b',
      ),
    ],
    'diplomacy': [
      BriefItem(
        'forum',
        'Negotiations',
        'Ongoing diplomatic discussions aimed at reducing tensions.',
        about: 'talks|negotiat|ceasefire|peace|deal',
      ),
      BriefItem(
        'globe',
        'International Response',
        'A broad global response, including diplomatic, economic and humanitarian efforts.',
        about: r'sanction|\bUN\b|\bEU\b|NATO|allies|support',
      ),
      BriefItem(
        'care',
        'Humanitarian Efforts',
        'Continued support for affected people through aid, services and international coordination.',
        image: _aid,
        about: r'\baid\b|humanitarian|prisoner|relief',
      ),
      BriefItem(
        'question',
        'Unresolved Questions',
        'Key issues remain, including conditions for a durable and lasting resolution.',
        about: 'territor|guarantee|demand|condition',
      ),
    ],
  },
  'Festival': {
    'traditions': [
      BriefItem(
        '',
        'Sacred rituals, prayers, discourses and centuries-old religious traditions.',
        '',
      ),
    ],
    'visitor': [
      BriefItem(
        'train',
        'Travel',
        'How to reach by road, rail and air.',
        about: 'train|rail|bus|flight|road|traffic',
      ),
      BriefItem(
        'shield',
        'Official advisories',
        'Updates and safety guidance from authorities.',
        about: 'police|safety|advisory|ban|security',
      ),
      BriefItem(
        'access',
        'Accessibility & facilities',
        'Information on facilities, crowd management and assistance.',
        about: 'facilit|crowd|camp|toilet|medical|works',
      ),
    ],
  },
  'Sports': {
    'highlights': [
      BriefItem(
        'people',
        'Squads',
        'Team line-ups and key updates.',
        image: _bat,
        about: 'squad|retain|release|auction|trade|sign',
      ),
      BriefItem(
        'star',
        'Player Watch',
        'Players to follow this season.',
        image: _ball,
        about: 'captain|injur|star|retire|player',
      ),
      BriefItem(
        'trophy',
        'Standings',
        'Will be updated once matches begin.',
        detail:
            'The points table opens with the first match. Until then there is nothing to rank.',
        image: _stadium,
      ),
    ],
  },
};

/// What is this topic's alone.
const _topics = <String, Map<String, List<BriefItem>>>{
  // Census 2027
  '6ac8cebb305328a0b61ba0e3': {
    // The dates of each stage; one with none is awaited.
    'milestones': [
      BriefItem('home', 'Houselisting', 'Apr–Sep 2026', about: 'done'),
      BriefItem('people', 'Enumeration', 'Feb 9–28, 2027'),
      BriefItem('growth', 'Results', ''),
    ],
  },
  '6ad6119c451965f7aeefad29': {
    'match': [
      BriefItem('', 'trade|tariff|goyal|deal|export|import|agreement', ''),
    ],
    'subtitle2': [BriefItem('', 'What the two sides are negotiating.', '')],
    'subtitle3': [
      BriefItem('', 'The issues that decide what the deal is worth.', ''),
    ],
    'subtitle4': [
      BriefItem('', 'How far the talks have come, and what is left.', ''),
    ],
    'business': [
      BriefItem(
        'coins',
        'Tariffs',
        'What Indian goods pay to enter the United States.',
        about: 'tariff|duty',
      ),
      BriefItem(
        'handshake',
        'Market Access',
        'What each country opens to the other’s goods.',
        about: 'market|access|import|export',
      ),
      BriefItem(
        'bolt',
        'Purchases',
        'Buying more US energy, aircraft and technology.',
        about: 'energy|aircraft|boeing|oil|LNG|technology',
      ),
    ],
    'issues': [
      BriefItem(
        'leaf',
        'Farm Interests',
        'India says farmers’ interests will not be compromised.',
        image: _growth,
        about: 'farm|dairy|agri|kisan',
      ),
      BriefItem(
        'growth',
        'Exports',
        'Textiles and other goods hope for a lower US tariff.',
        image: _trade,
        about: 'textile|export|garment|gems',
      ),
      BriefItem(
        'bolt',
        'Energy & Technology',
        'The United States wants India to buy more of both.',
        image: _energy,
        about: 'energy|oil|technology|LNG',
      ),
    ],
    'processTitle': [BriefItem('', 'Steps to a Deal', '')],
    'process': [
      BriefItem('doc', 'Framework', 'Agreed in February 2026.'),
      BriefItem('forum', 'Final Talks', 'A few issues remain.'),
      BriefItem('edit', 'Signing', 'No date announced.'),
    ],
    'more': [
      BriefItem(
        'binoculars',
        'What to Watch',
        'The final text, the tariff rate and a date for signing.',
      ),
      BriefItem(
        'folder',
        'Official Documents',
        'Statements from the Commerce Ministry.',
        url: 'https://www.commerce.gov.in',
        image: _docs,
      ),
    ],
  },
  // Russia-Ukraine War
  '6b102f207e30e98d3a82774f': {
    'since': [BriefItem('', 'Since 2014', '')],
    'match': [
      BriefItem(
        '',
        'ukrain|russia|putin|zelensky|kyiv|moscow|donetsk|ceasefire',
        '',
      ),
    ],
    'timeline': [
      BriefItem(
        '',
        '2014',
        'Russia annexes Crimea, and fighting begins in Ukraine’s eastern Donbas region.',
      ),
      BriefItem(
        '',
        '2022',
        'Russia launches a full-scale invasion, the war’s major turning point.',
      ),
    ],
    'impact': [
      BriefItem(
        'people',
        'Displacement',
        '5.9 million refugees abroad, and 3.7 million displaced at home.',
        detail: 'UN refugee agency (UNHCR) figures for 2026.',
        about: 'refugee|displac|flee|evacuat',
      ),
      BriefItem(
        'medical',
        'Essential Services',
        'Strikes on the power grid have cut heating, water and electricity.',
        about: 'power|grid|hospital|water|heating|energy',
      ),
      BriefItem(
        'box',
        'Aid Access',
        'The UN says 10.8 million people need humanitarian help.',
        detail:
            'The estimate is from the UN’s 2026 humanitarian plan for Ukraine, which aims to reach 3.6 million of them first.',
        image: _aid,
        about: r'\baid\b|humanitarian|relief',
      ),
    ],
    'diplomacy': [
      BriefItem(
        'forum',
        'Negotiations',
        'US-mediated talks in Abu Dhabi ended in November without a breakthrough.',
        about: 'talks|negotiat|ceasefire|peace|deal',
      ),
      BriefItem(
        'globe',
        'International Response',
        'Western countries back Ukraine with arms and money, and sanction Russia.',
        about: r'sanction|\bUN\b|\bEU\b|NATO|allies|support|US\b',
      ),
      BriefItem(
        'care',
        'Humanitarian Efforts',
        'The two sides have agreed to exchange prisoners.',
        detail:
            'Prisoner exchanges have gone on through the war, even when peace talks have stalled.',
        about: r'\baid\b|humanitarian|prisoner|exchange',
      ),
      BriefItem(
        'question',
        'Unresolved Questions',
        'Territory, security guarantees and a lasting ceasefire.',
        about: 'territor|guarantee|donetsk|donbas',
      ),
    ],
  },
  // US-Iran Conflict
  '6afb1b20dd6f0ff7c889e82e': {
    'since': [BriefItem('', 'Since February 2026', '')],
    'match': [
      BriefItem('', 'iran|hormuz|tehran|gulf|tanker|israel|blockade', ''),
    ],
    'timeline': [
      BriefItem(
        '',
        'February 2026',
        'The United States and Israel strike Iran, and the war begins.',
      ),
      BriefItem(
        '',
        'April 2026',
        'A ceasefire is followed by talks in Islamabad, which end without a deal.',
      ),
    ],
    'impact': [
      BriefItem(
        'people',
        'Displacement',
        'Up to 3.2 million people were displaced inside Iran by March 2026.',
        detail:
            'An estimate by the UN refugee agency (UNHCR) in March 2026. Many were displaced temporarily.',
        about: 'refugee|displac|flee|evacuat',
      ),
      BriefItem(
        'ship',
        'Shipping & Fuel',
        'Shipping through the Strait of Hormuz has been cut back sharply.',
        detail:
            'The strait is one of the world’s main routes for oil and gas, so the disruption reaches fuel prices far away.',
        image: _tanker,
        about: 'hormuz|ship|tanker|oil|fuel',
      ),
      BriefItem(
        'box',
        'Aid Access',
        'Slower shipping has delayed relief cargo to other crises too.',
        detail:
            'The UN’s relief chief has called for humanitarian cargo to be let through safely.',
        image: _aid,
        about: r'\baid\b|humanitarian|relief',
      ),
    ],
    'diplomacy': [
      BriefItem(
        'forum',
        'Negotiations',
        'Iran offers to reopen Hormuz if the US meets seven demands.',
        about: 'talks|negotiat|ceasefire|demand|deal',
      ),
      BriefItem(
        'globe',
        'International Response',
        'The G20 has backed safe shipping, including through Hormuz.',
        about: r'G20|\bUN\b|oman|allies|sanction',
      ),
      BriefItem(
        'care',
        'Humanitarian Efforts',
        'The UN has asked for safe passage for aid cargo.',
        image: _aid,
        about: r'\baid\b|humanitarian|relief',
      ),
      BriefItem(
        'question',
        'Unresolved Questions',
        'When Hormuz reopens, and when the US blockade ends.',
        about: 'hormuz|blockade|nuclear',
      ),
    ],
  },
  // IPL 2027
  '6af3eb589f13e75fcaf2771f': {
    'match': [
      BriefItem(
        '',
        r'IPL|auction|franchise|CSK|RCB|KKR|SRH|PBKS|LSG|Super Kings|Capitals|Titans|Royals|Indians|Knight Riders|Royal Challengers|Punjab Kings|Super Giants|Sunrisers',
        '',
      ),
    ],
    'line': [BriefItem('', 'T20 tournament', '')],
  },
  // Nashik Kumbh Mela 2027
  '6ac4f0485b4ee61143c80f51': {
    'match': [BriefItem('', 'kumbh|nashik|trimbak|godavari|simhastha', '')],
    'whatIs': [
      BriefItem(
        'info',
        'What is the Kumbh Mela?',
        'A landmark Hindu festival and pilgrimage held at sacred river sites.',
        detail:
            'It is held in turn at Prayagraj, Haridwar, Ujjain and Nashik. The Nashik gathering is also called the Simhastha, as it is timed to Jupiter entering Leo, or Simha.',
        image: _bath,
      ),
    ],
    'why': [
      BriefItem(
        '',
        'Nashik is one of the four Kumbh Mela sites, revered for the Godavari river, which rises near Trimbakeshwar.',
        '',
      ),
    ],
    'whyTitle': [BriefItem('', 'Why Nashik?', '')],
    'traditions': [
      BriefItem(
        '',
        'Pilgrims and the akharas, orders of holy men, bathe in the Godavari on set days, with prayers and discourses.',
        '',
      ),
    ],
    'fact': [
      BriefItem(
        '',
        'The Kumbh Mela rotates among four sacred cities, including Nashik, and returns to each about once in 12 years.',
        '',
      ),
    ],
    'photo': [BriefItem('', 'Bathing at Ramkund, Nashik', '', image: _snan)],
    'visitor': [
      BriefItem(
        'train',
        'Travel',
        'Nashik Road is the main railway station; Ozar is the nearest airport.',
        detail:
            'Trimbakeshwar is about 30 km from Nashik by road. Special trains and bus plans for the bathing days are announced closer to the dates.',
        image: _nashik,
        about: 'train|rail|bus|flight|road|traffic|highway',
      ),
      BriefItem(
        'shield',
        'Official advisories',
        'The main bathing days draw the biggest crowds: check notices first.',
        about: 'police|safety|advisory|ban|security|petition',
      ),
      BriefItem(
        'access',
        'Accessibility & facilities',
        'Roads, ghats and public facilities are being readied.',
        about: 'facilit|crowd|camp|toilet|medical|works|gadkari|corporation',
      ),
    ],
    'guidance': [
      BriefItem(
        'link',
        'Official guidance',
        'Visit the Maharashtra government portal for Kumbh Mela information.',
        url: 'https://simhasthamahakumbh.maharashtra.gov.in',
      ),
    ],
  },
  // Sabarimala Season 2026
  '6ad5629b451965f7aeefa375': {
    'match': [
      BriefItem(
        '',
        'sabarimala|pilgrim|ayyappa|pamba|sannidhanam|devaswom|makaravilakku|mandala',
        '',
      ),
    ],
    'whatIs': [
      BriefItem(
        'info',
        'What is the Mandala season?',
        'The yearly pilgrimage to the hill temple of Lord Ayyappa.',
        detail:
            'It has two parts: the 41-day Mandala season, which ends with the Mandala Pooja, and the Makaravilakku festival in January.',
      ),
    ],
    'whyTitle': [BriefItem('', 'Why Sabarimala?', '')],
    'why': [
      BriefItem(
        '',
        'The temple of Lord Ayyappa stands on a forested hill in Kerala’s Pathanamthitta district, reached on foot from Pamba.',
        '',
      ),
    ],
    'traditions': [
      BriefItem(
        '',
        'Pilgrims keep a 41-day vow, dress in black or blue, and carry the irumudi, a bundle of offerings.',
        '',
      ),
    ],
    'fact': [
      BriefItem(
        '',
        'Only pilgrims carrying the irumudi may climb the 18 sacred steps to the shrine.',
        '',
      ),
    ],
    'visitor': [
      BriefItem(
        'train',
        'Travel',
        'Chengannur is a main railhead; buses run to Nilakkal and Pamba.',
        detail: 'From Pamba the climb to the temple is on foot.',
        about: 'train|rail|bus|flight|road|vehicle',
      ),
      BriefItem(
        'shield',
        'Official advisories',
        'Book a darshan slot before setting out; daily numbers are limited.',
        about: 'police|court|limit|booking|queue|rush',
      ),
      BriefItem(
        'access',
        'Accessibility & facilities',
        'Medical help and rest points along the climb, and dolis for hire.',
        about: 'facilit|medical|insurance|water|waste',
      ),
    ],
    'guidance': [
      BriefItem(
        'link',
        'Official guidance',
        'Book darshan on the Travancore Devaswom Board’s portal.',
        url: 'https://sabarimalaonline.org',
      ),
    ],
  },
  // Magh Mela 2027
  '6b01e0786e6b73dd07a6cf03': {
    'match': [BriefItem('', 'magh|prayagraj|sangam|mela|snan', '')],
    'whatIs': [
      BriefItem(
        'info',
        'What is the Magh Mela?',
        'A yearly gathering to bathe at the Sangam in the month of Magh.',
        detail:
            'It begins around Makar Sankranti and runs to Maha Shivratri. Every twelfth year it becomes the Maha Kumbh, last held in 2025.',
        image: _bath,
      ),
    ],
    'whyTitle': [BriefItem('', 'Why Prayagraj?', '')],
    'why': [
      BriefItem(
        '',
        'At the Sangam the Ganga meets the Yamuna and, by belief, the unseen Saraswati.',
        '',
      ),
    ],
    'traditions': [
      BriefItem(
        '',
        'Kalpavasis camp by the river for a month, bathing daily and living simply.',
        '',
      ),
    ],
    'fact': [
      BriefItem(
        '',
        'Every twelfth year the Magh Mela grows into the Maha Kumbh, last held at Prayagraj in 2025.',
        '',
      ),
    ],
    'visitor': [
      BriefItem(
        'train',
        'Travel',
        'Prayagraj Junction is the main station; the city has an airport.',
        about: 'train|rail|bus|flight|road',
      ),
      BriefItem(
        'shield',
        'Official advisories',
        'Mauni Amavasya draws the biggest crowd: check notices first.',
        about: 'police|safety|security|drone|CCTV',
      ),
      BriefItem(
        'access',
        'Accessibility & facilities',
        'Ghats, pontoon bridges and camps are being set up.',
        about: 'bridge|ghat|camp|works|power',
      ),
    ],
    'guidance': [
      BriefItem(
        'link',
        'Official guidance',
        'Visit the Prayagraj district’s site for notices.',
        url: 'https://prayagraj.nic.in',
      ),
    ],
  },
  // PM Modi’s Canada Visit 2026
  '6ae460509a48d062ece80ff6': {
    'match': [BriefItem('', 'canada|carney|ottawa|toronto|canadian', '')],
    'stops': [
      BriefItem(
        'pin',
        'Toronto',
        'Diaspora event at Rogers Centre on 11 December.',
        image: _toronto,
        about: 'toronto|diaspora|rogers',
      ),
      BriefItem(
        'pin',
        'Ottawa',
        'Talks with Prime Minister Mark Carney on 12 December.',
        image: _ottawa,
        about: 'ottawa|carney|talks',
      ),
    ],
    'moments': [
      BriefItem('people', 'Leaders’ talks', '', about: 'carney|talks'),
      BriefItem(
        'institution',
        'Ceremonial welcome',
        '',
        about: 'welcome|parliament hill',
      ),
      BriefItem('globe', 'Diaspora event', '', about: 'diaspora|indian'),
    ],
    'leaders': [
      BriefItem(
        'people',
        'Narendra Modi',
        'Prime Minister of India',
        image: 'assets/prime_ministers/narendra_modi_2024.jpg',
        about: 'modi',
      ),
      BriefItem(
        'people',
        'Mark Carney',
        'Prime Minister of Canada',
        image: _carney,
        about: 'carney',
      ),
    ],
    'focus': [
      BriefItem(
        'coins',
        'Trade',
        'Talks on a trade agreement were concluded.',
        image: _trade,
        about: 'trade|tariff|export',
      ),
      BriefItem(
        'bolt',
        'Energy',
        'Nuclear, uranium and energy cooperation to deepen.',
        image: _energy,
        about: 'energy|uranium|nuclear',
      ),
      BriefItem(
        'people',
        'Education',
        'Five education and mobility initiatives were announced.',
        image: _globe,
        about: 'education|student|visa|mobility',
      ),
    ],
    'outcomes': [
      BriefItem(
        'forum',
        'Discussions',
        'Trade, nuclear energy, defence and security led the talks.',
        about: 'talks|discuss|carney',
      ),
      BriefItem(
        'handshake',
        'Agreements',
        '21 agreements and initiatives, with trade talks concluded.',
        about: 'agreement|pact|deal|sign',
      ),
      BriefItem(
        'checklist',
        'Next Steps',
        'The trade agreement is due to be signed in 2027.',
        about: '2027|sign|next',
      ),
    ],
    'means': [
      BriefItem(
        'growth',
        'Trade',
        'Target of C\$70 billion by 2030',
        about: 'trade|billion',
      ),
      BriefItem(
        'people',
        'Cooperation',
        'Closer defence, security and nuclear ties',
        about: 'defence|security|nuclear',
      ),
    ],
  },
};

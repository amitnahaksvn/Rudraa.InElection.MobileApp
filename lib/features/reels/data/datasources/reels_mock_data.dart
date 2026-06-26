import '../../domain/entities/leaning_data.dart';
import '../../domain/entities/reel_card.dart';

final List<ReelCard> mockReelCards = [
  HookCard(
    id: 'ec',
    topic: 'Election Commission',
    factCheck: FactCheck.disputed,
    readers: 24130,
    likes: 3420,
    comments: 512,
    shares: 240,
    leaning: const LeaningData(left: 34, center: 41, right: 25, sources: 124),
    outlets: const [
      OutletDot(name: 'Janvani', lean: -52),
      OutletDot(name: 'Frontline', lean: -32),
      OutletDot(name: 'Daily Ledger', lean: -6),
      OutletDot(name: 'Bharat Ch.', lean: 10),
      OutletDot(name: 'Meridian', lean: 30),
      OutletDot(name: 'Capital', lean: 50),
    ],
    headline: 'Poll-spending limits revised weeks before the state vote',
    hook: '124 newsrooms covered this. Not two of them agree on what it means.',
    reveal: 'Coverage is split almost evenly — rarer than it sounds.',
  ),

  PollCard(
    id: 'coast',
    topic: 'Infrastructure',
    factCheck: FactCheck.verified,
    readers: 18420,
    likes: 1880,
    comments: 333,
    shares: 150,
    leaning: const LeaningData(left: 10, center: 43, right: 47, sources: 73),
    outlets: const [
      OutletDot(name: 'Janvani', lean: -26),
      OutletDot(name: 'Frontline', lean: -8),
      OutletDot(name: 'Daily Ledger', lean: 14),
      OutletDot(name: 'Bharat Ch.', lean: 22),
      OutletDot(name: 'Meridian', lean: 44),
      OutletDot(name: 'Capital', lean: 56),
    ],
    headline: 'Centre clears ₹40,000-crore coastal infrastructure package',
    prompt: 'Before you scroll — where do you think 73 outlets landed on this?',
    actualLean: 'right',
  ),

  BlindspotCard(
    id: 'farm',
    topic: 'Agriculture',
    factCheck: FactCheck.disputed,
    readers: 9320,
    likes: 760,
    comments: 128,
    shares: 54,
    leaning: const LeaningData(left: 48, center: 34, right: 18, sources: 64),
    outlets: const [
      OutletDot(name: 'Janvani', lean: -55),
      OutletDot(name: 'Frontline', lean: -40),
      OutletDot(name: 'Daily Ledger', lean: -18),
      OutletDot(name: 'Bharat Ch.', lean: 5),
      OutletDot(name: 'Meridian', lean: 28),
      OutletDot(name: 'Capital', lean: 44),
    ],
    headline: 'Mandi traders report sharp volume drop after subsidy switch',
    blindMessage:
        "You've seen 5 left-leaning takes on this today. You haven't seen the right.",
    missingLean: 'right',
    otherFrames: const [
      AlternativeFrame(
        outlet: 'Capital News',
        frame:
            'Wholesale markets reel as the old subsidy vanishes overnight.',
        lean: 'right',
      ),
      AlternativeFrame(
        outlet: 'Meridian Post',
        frame:
            'Direct transfers reached 4.1 crore farmers — markets will adapt.',
        lean: 'right',
      ),
    ],
  ),

  SplitCard(
    id: 'data',
    topic: 'Technology',
    factCheck: FactCheck.verified,
    readers: 6110,
    likes: 1240,
    comments: 96,
    shares: 88,
    leaning: const LeaningData(left: 38, center: 40, right: 22, sources: 38),
    outlets: const [
      OutletDot(name: 'Janvani', lean: -44),
      OutletDot(name: 'Frontline', lean: -22),
      OutletDot(name: 'Daily Ledger', lean: 4),
      OutletDot(name: 'Bharat Ch.', lean: 16),
      OutletDot(name: 'Meridian', lean: 36),
      OutletDot(name: 'Capital', lean: 52),
    ],
    headline: 'Data-privacy penalties land on two large firms',
    sides: const [
      SidePerspective(
        side: 'Left',
        outlet: 'Frontline 24',
        frame: 'Enforcement at last — but only after two major breaches.',
      ),
      SidePerspective(
        side: 'Centre',
        outlet: 'The Daily Ledger',
        frame: 'First penalties land under the year-old privacy act.',
      ),
      SidePerspective(
        side: 'Right',
        outlet: 'Capital News',
        frame: 'Compliance costs are squeezing smaller firms hardest.',
      ),
    ],
  ),

  SentimentCard(
    id: 'leader',
    topic: 'Pulse',
    factCheck: FactCheck.none,
    readers: 31200,
    likes: 5120,
    comments: 903,
    shares: 410,
    leaning: const LeaningData(left: 33, center: 34, right: 33, sources: 89),
    outlets: const [
      OutletDot(name: 'Janvani', lean: -30),
      OutletDot(name: 'Frontline', lean: -12),
      OutletDot(name: 'Daily Ledger', lean: 2),
      OutletDot(name: 'Bharat Ch.', lean: 14),
      OutletDot(name: 'Meridian', lean: 28),
      OutletDot(name: 'Capital', lean: 44),
    ],
    personName: 'A. Mehrotra',
    personRole: 'Finance Minister · National Front',
    personInitials: 'AM',
    prompt: 'How are you reading A. Mehrotra this week?',
    positive: 41,
    neutral: 33,
    negative: 26,
    sparkData: [58, 55, 60, 53, 46, 50, 63, 67, 60, 56, 62, 69],
    driver:
        'The coastal package lifted approval through October; a budget-audit dispute capped it.',
  ),
];

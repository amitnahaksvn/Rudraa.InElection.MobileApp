import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/event_page.dart';
import 'package:in_election/features/pulse/presentation/feed_pulse_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_brief_page.dart';
import 'package:in_election/features/pulse/presentation/pulse_event_pages.dart';

Future<void> _preloadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final w in [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
    ]) {
      GoogleFonts.inter(fontWeight: w);
    }
    GoogleFonts.lora(fontWeight: FontWeight.w700);
    await GoogleFonts.pendingFonts();
  });
  await tester.pump();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PulseEvent.news = (_) async => const <NewsArticle>[];
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget child, {
    bool dark = true,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _preloadFonts(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets(
    'Briefing page shows In 10 Seconds, asymmetric stats, and focus pills',
    (tester) async {
      const budget = PulseEvent(
        incidentId: 'budget1',
        name: 'Union Budget 2027',
        status: 'Upcoming',
        type: 'UnionBudget',
        expectedDate: '2027-02-01',
        tagline: 'Tax proposals and capex roadmap for 2027–28.',
        details: {
          'venue': 'New Delhi',
          'highlights': [
            {'icon': 'coins', 'value': '₹53.5 L cr', 'label': 'Total spending'},
            {'icon': 'infra', 'value': '₹12.2 L cr', 'label': 'Capex'},
            {'icon': 'target', 'value': '4.3%', 'label': 'Fiscal deficit'},
          ],
          'focus': [
            {'icon': 'infra', 'label': 'Capital spending'},
            {'icon': 'coins', 'label': 'Tax & STT review'},
          ],
          'agenda': [
            {
              'date': 'Feb 1, 2027',
              'text': 'Union Budget expected in Parliament',
            },
          ],
        },
      );

      await pumpScreen(tester, const EventPage(event: budget));

      expect(find.text('IN 10 SECONDS'), findsOneWidget);
      expect(find.text('₹53.5 L cr'), findsOneWidget);
      expect(find.text('Capital spending'), findsOneWidget);
      expect(find.text('ON THE TABLE'), findsOneWidget);
      expect(find.text('Union Budget expected in Parliament'), findsOneWidget);
    },
  );

  testWidgets(
    'Conflict page surfaces involved parties and Current Flashpoint',
    (tester) async {
      const conflict = PulseEvent(
        incidentId: 'iran1',
        name: 'US-Iran Conflict',
        status: 'Ongoing',
        type: 'Conflict',
        details: {
          'participants': [
            {'name': 'USA', 'flag': '🇺🇸'},
            {'name': 'Iran', 'flag': '🇮🇷'},
          ],
          'highlights': [
            {'icon': 'flag', 'value': '30+', 'label': 'Ship attacks'},
            {'icon': 'doc', 'value': '7', 'label': 'Demands'},
          ],
          'moments': [
            {
              'date': '9 Dec 2026',
              'text': 'Blockade halts Iranian energy exports',
            },
          ],
        },
      );

      await pumpScreen(tester, const EventPage(event: conflict));

      expect(find.text('🇺🇸 USA'), findsOneWidget);
      expect(find.text('🇮🇷 Iran'), findsOneWidget);
      expect(find.textContaining('CURRENT FLASHPOINT'), findsOneWidget);
      expect(find.text('30+'), findsOneWidget);
    },
  );

  testWidgets(
    'Festival page shows Next Sacred Date and expands full calendar',
    (tester) async {
      const festival = PulseEvent(
        incidentId: 'sabarimala1',
        name: 'Sabarimala Season 2026',
        status: 'Ongoing',
        type: 'Festival',
        details: {
          'venue': 'Sabarimala, Kerala',
          'highlights': [
            {'icon': 'people', 'value': '90,000', 'label': 'Daily darshan'},
            {'icon': 'infra', 'value': '204', 'label': 'Special trains'},
          ],
          'agenda': [
            {'date': 'Dec 27, 2026', 'text': 'Mandala Pooja'},
            {'date': 'Jan 14, 2027', 'text': 'Makaravilakku'},
          ],
        },
      );

      await pumpScreen(tester, const EventPage(event: festival), dark: false);

      expect(find.text('NEXT SACRED DATE'), findsOneWidget);
      expect(find.text('Mandala Pooja'), findsOneWidget);
      expect(find.text('90,000'), findsOneWidget);

      await tester.tap(find.textContaining('View full sacred calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Makaravilakku'), findsOneWidget);
    },
  );

  testWidgets(
    'Sports page highlights Big Moves and restores IPL franchises strip',
    (tester) async {
      const ipl = PulseEvent(
        incidentId: 'ipl1',
        name: 'IPL 2027',
        status: 'Upcoming',
        type: 'Sports',
        expectedDate: '2027-03',
        details: {
          'highlights': [
            {'icon': 'people', 'value': '66', 'label': 'Slots'},
            {'icon': 'coins', 'value': '₹47.45 cr', 'label': 'Top purse'},
          ],
          'moments': [
            {'date': '17 Nov 2026', 'text': 'MS Dhoni retires from the IPL'},
            {
              'date': '11 Nov 2026',
              'text': 'Hardik Pandya traded to Punjab Kings',
            },
          ],
        },
      );

      await pumpScreen(tester, const EventPage(event: ipl));

      expect(find.text('BIG MOVES & BUZZ'), findsOneWidget);
      expect(find.text('MS Dhoni retires from the IPL'), findsOneWidget);
      expect(find.text('CSK'), findsOneWidget);
    },
  );

  testWidgets('Tour page renders interactive multi-stop itinerary', (
    tester,
  ) async {
    const tour = PulseEvent(
      incidentId: 'tour1',
      name: 'PM Modi’s Four-Nation Visit 2026',
      status: 'Ongoing',
      type: 'Tour',
      details: {
        'participants': [
          {'name': 'Czechia', 'flag': '🇨🇿'},
          {'name': 'Canada', 'flag': '🇨🇦'},
        ],
        'agenda': [
          {'date': 'Dec 10–11', 'text': 'Prague: Strategic Partnership signed'},
          {'date': 'Dec 11–12', 'text': 'Ottawa: Trade deal talks concluded'},
        ],
      },
    );

    await pumpScreen(tester, const EventPage(event: tour));

    expect(find.text('Strategic Partnership signed'), findsOneWidget);
    await tester.tap(find.text('Ottawa'));
    await tester.pumpAndSettle();
    expect(find.text('Trade deal talks concluded'), findsOneWidget);
  });

  testWidgets('Concluded Summit promotes Summit Results and filters guests', (
    tester,
  ) async {
    const brics = PulseEvent(
      incidentId: 'brics1',
      name: 'BRICS Summit 2026',
      status: 'Ended',
      type: 'Summit',
      actualStartDate: '2026-09-12',
      actualEndDate: '2026-09-13',
      details: {
        'why': 'Major emerging economies coordinate on trade and payments.',
        'outcomes': [
          'New Delhi Declaration adopted unanimously',
          'Backed linked payment systems',
        ],
        'participants': [
          {'name': 'India', 'flag': '🇮🇳'},
        ],
        'guests': [
          {'name': 'Vietnam', 'flag': '🇻🇳'},
        ],
      },
    );

    await pumpScreen(tester, const EventPage(event: brics));

    expect(find.text('WHY THIS MATTERS'), findsOneWidget);
    expect(find.text('SUMMIT RESULTS'), findsOneWidget);
    expect(
      find.text('New Delhi Declaration adopted unanimously'),
      findsOneWidget,
    );
    expect(find.text('Vietnam'), findsOneWidget);
  });

  testWidgets(
    'In-Feed FeedPulsePage renders compact snapshot with Open Full Brief CTA',
    (tester) async {
      const event = PulseEvent(
        incidentId: 'trade1',
        name: 'India-US Trade Deal',
        status: 'Ongoing',
        type: 'Briefing',
        details: {
          'highlights': [
            {'icon': 'target', 'value': '\$500 bn', 'label': 'Trade target'},
          ],
        },
      );

      await pumpScreen(tester, FeedPulsePage(event: event, onPast: (_) {}));

      expect(find.byType(EventPage), findsOneWidget);
      expect(find.text('India-US Trade Deal'), findsOneWidget);
      expect(find.text('\$500 bn'), findsOneWidget);
      expect(find.textContaining('Open Full Brief'), findsOneWidget);
    },
  );

  testWidgets('60-Second Pulse Brief filters topics and opens event page', (
    tester,
  ) async {
    const events = [
      PulseEvent(
        incidentId: 'e1',
        name: 'Union Budget 2027',
        status: 'Upcoming',
        type: 'UnionBudget',
      ),
      PulseEvent(
        incidentId: 'e2',
        name: 'US-Iran Conflict',
        status: 'Ongoing',
        type: 'Conflict',
      ),
    ];

    await pumpScreen(tester, const PulseBriefPage(initialEvents: events));

    expect(find.text('60-Second Brief'), findsOneWidget);
    expect(find.text('Union Budget 2027'), findsOneWidget);
    expect(find.text('US-Iran Conflict'), findsOneWidget);

    await tester.tap(find.text('Live'));
    await tester.pumpAndSettle();
    expect(find.text('US-Iran Conflict'), findsOneWidget);
    expect(find.text('Union Budget 2027'), findsNothing);
  });

  testWidgets('StateElectionPage displays majority magic number pill', (
    tester,
  ) async {
    const up = PulseEvent(
      incidentId: 'up1',
      name: 'Uttar Pradesh Assembly Election 2027',
      status: 'Upcoming',
      type: 'StateElection',
      seats: 403,
    );

    await pumpScreen(tester, StateElectionPage(event: up));
    expect(find.textContaining('202 FOR A MAJORITY'), findsOneWidget);
  });
}

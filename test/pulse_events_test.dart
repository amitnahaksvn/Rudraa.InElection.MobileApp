import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/pulse_page.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('Dates read as the days known, or the month expected', () {
    const session = PulseEvent(
      incidentId: 'a',
      name: 'Parliament Winter Session 2026',
      status: 'Upcoming',
      actualStartDate: '2026-12-21',
      actualEndDate: '2026-12-30',
    );
    expect(session.when, 'Dec 21–30');
    expect(session.title, 'Parliament Winter Session');
    const election = PulseEvent(
      incidentId: 'b',
      name: 'Goa Assembly Election 2027',
      status: 'Upcoming',
      expectedDate: '2027-02',
    );
    expect(election.when, 'Feb 2027');
  });

  testWidgets('Pulse shows the events the server lists', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final w in [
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
    final before = PulseEvent.load;
    addTearDown(() => PulseEvent.load = before);
    PulseEvent.load = () async => [
      for (final json in _server) PulseEvent.fromJson(json),
    ];
    await tester.pumpWidget(const MaterialApp(home: PulsePage()));
    await tester.pumpAndSettle();

    expect(find.text('Parliament Winter Session'), findsOneWidget);
    expect(find.text('Uttar Pradesh'), findsOneWidget);
    expect(find.text('Goa'), findsOneWidget);
    expect(find.text('Union Budget'), findsOneWidget);

    // Each circle opens its own page.
    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No results yet.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elections'));
    await tester.pumpAndSettle();
    expect(find.text('5 events'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // "View all" has every event.
    await tester.tap(find.text('View all →'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Goa Assembly Election'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('G20 Summit 2027'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

const _server = <Map<String, dynamic>>[
  {
    'incidentId': '6afa8117dd6f0ff7c8899427',
    'name': 'Union Budget 2027',
    'status': 'Upcoming',
    'type': 'UnionBudget',
    'expectedDate': '2027-02-01',
    'developments': 14,
  },
  {
    'incidentId': '6b12caa9475729c1404c91af',
    'name': 'Parliament Winter Session 2026',
    'status': 'Upcoming',
    'order': 1,
    'type': 'ParliamentSession',
    'tagline': 'A short, seven-sitting session with big Bills on the table',
    'expectedDate': '2026-12',
    'expectedEndDate': null,
    'actualStartDate': '2026-12-21',
    'actualEndDate': '2026-12-30',
    'imageUrl': null,
    'imageCredit': null,
    'developments': 5,
  },
  {
    'incidentId': '6aa6ab90ae38b6b1a37bce07',
    'name': 'Uttar Pradesh Assembly Election 2027',
    'status': 'Upcoming',
    'order': 2,
    'type': 'StateElection',
    'tagline': 'India’s biggest state chooses its next government',
    'expectedDate': '2027-02',
    'expectedEndDate': null,
    'actualStartDate': null,
    'actualEndDate': null,
    'imageUrl': null,
    'imageCredit': null,
    'developments': 243,
  },
  {
    'incidentId': '6aa815e8e729634f9fcb754a',
    'name': 'Punjab Assembly Election 2027',
    'status': 'Upcoming',
    'order': 3,
    'type': 'StateElection',
    'tagline': 'Punjab gets ready to pick its next Assembly',
    'expectedDate': '2027-02',
    'expectedEndDate': null,
    'actualStartDate': null,
    'actualEndDate': null,
    'imageUrl': null,
    'imageCredit': null,
    'developments': 104,
  },
  {
    'incidentId': '6aa7a8dee729634f9fcb6d11',
    'name': 'Uttarakhand Assembly Election 2027',
    'status': 'Upcoming',
    'order': 4,
    'type': 'StateElection',
    'tagline': 'The hill state heads back to the ballot',
    'expectedDate': '2027-02',
    'expectedEndDate': null,
    'actualStartDate': null,
    'actualEndDate': null,
    'imageUrl': null,
    'imageCredit': null,
    'developments': 20,
  },
  {
    'incidentId': '6ad4fdab5e10090d3c6db8ae',
    'name': 'Manipur Assembly Election 2027',
    'status': 'Upcoming',
    'order': 5,
    'type': 'StateElection',
    'tagline': 'Manipur’s vote for a new Assembly',
    'expectedDate': '2027-02',
    'expectedEndDate': null,
    'actualStartDate': null,
    'actualEndDate': null,
    'imageUrl': null,
    'imageCredit': null,
    'developments': 6,
  },
  {
    'incidentId': '6a9ffc57066dccc65fc97baf',
    'name': 'Goa Assembly Election 2027',
    'status': 'Upcoming',
    'order': 6,
    'type': 'StateElection',
    'tagline': 'Goa decides who governs next',
    'expectedDate': '2027-02',
    'expectedEndDate': null,
    'actualStartDate': null,
    'actualEndDate': null,
    'imageUrl': null,
    'imageCredit': null,
    'developments': 10,
  },
];

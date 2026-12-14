import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/pulse_page.dart';

/// Waits out the page's transitions. Not pumpAndSettle: a picture that is
/// still loading shimmers for as long as it takes.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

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
    final page = PulsePageContent.load;
    addTearDown(() => PulsePageContent.load = page);
    PulsePageContent.load = () async => const PulsePageContent(
      majorEvents: PulseTile(title: 'Major\nEvents Ahead'),
      manifestos: PulseTile(title: 'Party\nManifestos'),
    );
    await tester.pumpWidget(const MaterialApp(home: PulsePage()));
    await _settle(tester);

    expect(find.text('Parliament\nWinter Session'), findsOneWidget);
    expect(find.text('Uttar Pradesh\nAssembly Election'), findsOneWidget);
    expect(find.text('Punjab\nAssembly Election'), findsOneWidget);
    expect(find.text('Union\nBudget'), findsOneWidget);

    expect(find.text('Major\nEvents Ahead'), findsOneWidget);
    expect(find.text('Party\nManifestos'), findsOneWidget);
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

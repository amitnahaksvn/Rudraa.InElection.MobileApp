import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/pulse/data/election_landscape.dart';
import 'package:in_election/features/pulse/data/election_outlook.dart';
import 'package:in_election/features/pulse/data/election_results.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/state_election_page.dart';

const _states = {
  'Uttar Pradesh': ('6aa6ab90ae38b6b1a37bce07', 403),
  'Punjab': ('6aa815e8e729634f9fcb754a', 117),
  'Uttarakhand': ('6aa7a8dee729634f9fcb6d11', 70),
  'Manipur': ('6ad4fdab5e10090d3c6db8ae', 60),
  'Goa': ('6a9ffc57066dccc65fc97baf', 40),
};

PulseEvent _event(
  String state, {
  Map<String, dynamic> details = const {},
  String? url = 'x',
}) => PulseEvent(
  incidentId: _states[state]!.$1,
  name: '$state Assembly Election 2027',
  status: 'Upcoming',
  type: 'StateElection',
  expectedDate: '2027-02',
  seats: _states[state]!.$2,
  details: details,
  election: StateElection(
    voters: '1 Cr',
    lastResultYear: 2022,
    expectedLabel: 'Feb 2027',
    stateName: state,
    resultsUrl: url,
    milestones: const [
      (name: 'Model Code of Conduct', date: 'Expected Jan 2027', done: false),
      (name: 'Notification', date: 'TBA', done: false),
      (name: 'Nomination Process', date: 'TBA', done: false),
      (name: 'Polling', date: 'TBA', done: false),
      (name: 'Results', date: 'TBA', done: false),
    ],
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() {
    ElectionOutlook.load = ElectionOutlook.fetch;
    ElectionResult.load = ElectionResult.fetch;
    PulseEvent.keyStories = (_) async => const [];
    PulseEvent.news = (_) async => const [];
  });

  /// Reads the state's published file, as the app would.
  void publish(String state) {
    final body = File(
      'docs/election-results/${_states[state]!.$1}.json',
    ).readAsStringSync();
    ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
    ElectionResult.load = (_) async => ElectionResult.parse(body);
  }

  Future<void> open(
    WidgetTester tester,
    PulseEvent event, {
    Size size = const Size(390, 780),
  }) async {
    tester.view.physicalSize = size;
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
    await tester.pumpWidget(MaterialApp(home: StateElectionPage(event: event)));
    // The light over a photo on its way never settles.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  }

  Future<void> page(WidgetTester tester, int i) async {
    await tester.tap(find.byKey(ValueKey('election-dot-$i')));
    for (var n = 0; n < 8; n++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);
  }

  for (final state in _states.keys) {
    for (final size in const [
      Size(320, 568),
      Size(390, 780),
      Size(800, 1100),
    ]) {
      testWidgets('All five pages of $state fit $size', (tester) async {
        publish(state);
        await open(tester, _event(state), size: size);
        expect(find.text('Previous Result (2022)'), findsOneWidget);
        for (final (i, title) in [
          (1, 'Political Landscape'),
          (2, 'Party Manifestos'),
          (3, 'Opinion Polls'),
          (4, 'Election Roadmap'),
        ]) {
          await page(tester, i);
          expect(find.text(title), findsOneWidget);
        }
        expect(find.text('Feb – Mar 2027 (Expected)'), findsOneWidget);
        expect(find.text('Mar 2027 (Expected)'), findsOneWidget);
      });
    }
  }

  testWidgets('A party with no manifesto is said to have none', (tester) async {
    publish('Uttar Pradesh');
    await open(tester, _event('Uttar Pradesh'));
    await page(tester, 2);
    expect(find.text('Samajwadi Party'), findsOneWidget);
    expect(find.text('Released: 26 Nov 2026'), findsOneWidget);
    // The first is the mark's letters, the last the name under it.
    await tester.tap(find.text('BJP').last);
    await tester.pump();
    expect(find.text('Manifesto awaited'), findsOneWidget);
    expect(find.text('Released: 26 Nov 2026'), findsNothing);
  });

  testWidgets('A theme shows what each party promises on it', (tester) async {
    publish('Uttar Pradesh');
    await open(tester, _event('Uttar Pradesh'));
    await page(tester, 2);
    await tester.tap(find.text('Farmers'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Waive farm loans'), findsOneWidget);
  });

  testWidgets('A poll gives its verdict, and another can be chosen', (
    tester,
  ) async {
    publish('Uttar Pradesh');
    await open(tester, _event('Uttar Pradesh'));
    await page(tester, 3);
    expect(find.text('Too Close to Call'), findsOneWidget);
    expect(find.text('The two ranges overlap'), findsOneWidget);
    expect(find.text('177–215'), findsOneWidget);
    await tester.tap(find.text('Matrize'));
    await tester.pump();
    expect(find.text('NDA Ahead'), findsOneWidget);
    expect(find.text('202 seats needed for a majority'), findsOneWidget);
  });

  testWidgets('With no poll the last result stands in, and says so', (
    tester,
  ) async {
    publish('Manipur');
    await open(tester, _event('Manipur'));
    await page(tester, 3);
    expect(find.text('No Poll Yet'), findsOneWidget);
    expect(find.text('Seats won in 2022, not a forecast'), findsOneWidget);
    expect(find.text('Last Result'), findsOneWidget);
  });

  testWidgets('A file that cannot be had can be asked for again', (
    tester,
  ) async {
    ElectionOutlook.load = (_) async => throw const SocketException('off');
    ElectionResult.load = (_) async => throw const SocketException('off');
    await open(tester, _event('Goa'));
    await page(tester, 1);
    // What the app holds is there without the network.
    expect(find.text('Main challenger'), findsOneWidget);
    await page(tester, 3);
    expect(find.text('Could not load. Try again'), findsOneWidget);
    publish('Goa');
    await tester.tap(find.text('Could not load. Try again'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('NDA Ahead'), findsOneWidget);
  });

  testWidgets('Few key stories are followed by the newest', (tester) async {
    NewsArticle story(String id) => NewsArticle(
      id: id,
      title: 'Story $id',
      summary: '',
      source: 'PTI',
      url: '',
      category: 'News',
    );
    PulseEvent.keyStories = (_) async => [story('1')];
    PulseEvent.news = (_) async => [story('1'), story('2')];
    await open(tester, _event('Goa', url: null));
    await page(tester, 4);
    expect(find.text('Story 1'), findsOneWidget);
    expect(find.text('Story 2'), findsOneWidget);
  });

  test('The server\'s landscape wins over the one in the app', () {
    final given = ElectionLandscape.of(
      _event(
        'Goa',
        details: {
          'about': 'From the server.',
          'landscape': {
            'leaders': [
              {'party': 'XYZ', 'role': 'New party'},
              {'role': 'no name'},
            ],
          },
        },
      ),
    );
    expect(given.about, 'From the server.');
    expect(given.leaders.single.party, 'XYZ');
    // What it leaves out is still the app's.
    expect(given.others, isNotEmpty);
    expect(given.points, hasLength(4));
  });

  test('A state the app does not know is read off its last result', () {
    final last = ElectionResult.parse(
      File(
        'docs/election-results/${_states['Goa']!.$1}.json',
      ).readAsStringSync(),
    ).first;
    final read = ElectionLandscape.of(
      const PulseEvent(incidentId: 'new', name: 'Kerala', status: ''),
      last: last,
    );
    expect(read.leaders.map((p) => p.role), [
      'Ruling party',
      'Main challenger',
      'In the contest',
    ]);
  });

  test('All five states are written up in full', () {
    for (final state in _states.keys) {
      final l = ElectionLandscape.of(_event(state));
      expect(l.leaders, hasLength(3), reason: state);
      expect(l.leaders.every((p) => p.photo != null), isTrue, reason: state);
      expect(l.others, hasLength(3), reason: state);
      expect(l.points, hasLength(4), reason: state);
    }
  });
}

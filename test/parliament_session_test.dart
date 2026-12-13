import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/presentation/pulse_event_pages.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PulseEvent.news = (_) async => const [];
    SessionInfo.file = (_) async => null;
  });

  Map<String, dynamic> json(Map<String, dynamic> session) => {
    'incidentId': 'x',
    'name': 'Winter Session 2026',
    'status': 'Upcoming',
    'type': 'ParliamentSession',
    'actualStartDate': '2026-12-21',
    'actualEndDate': '2026-12-30',
    'session': session,
  };

  testWidgets('sections come from the session data', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final event = PulseEvent.fromJson(
      json({
        'offDays': ['2026-12-25'],
        'highlights': [
          {'title': 'Key bill', 'detail': 'Up for passage'},
        ],
        'billCount': 12,
        'watch': ['Opposition walkout'],
        'liveUrl': 'https://example.com/live',
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: ParliamentSessionPage(event: event)),
    );
    await tester.pump();
    expect(find.text('Key Highlights'), findsOneWidget);
    expect(find.text('Bills at a Glance'), findsOneWidget);
    expect(find.text('What to Watch'), findsOneWidget);
    expect(find.text('Follow Live Updates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no data, no extra sections', (tester) async {
    final event = PulseEvent.fromJson(json({}));
    await tester.pumpWidget(
      MaterialApp(home: ParliamentSessionPage(event: event)),
    );
    await tester.pump();
    expect(find.text('Key Highlights'), findsNothing);
    expect(find.text('Bills at a Glance'), findsNothing);
    expect(find.text('Follow Live Updates'), findsNothing);
    expect(find.text('Starts'), findsOneWidget);
  });
}

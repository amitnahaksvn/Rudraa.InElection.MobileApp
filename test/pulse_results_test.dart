import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/election_results.dart';
import 'package:in_election/features/pulse/presentation/election_results_page.dart';

String _election(int year, int seats) =>
    '{"year":$year,"totalSeats":403,"majority":202,"largestParty":"BJP",'
    '"governmentParty":"BJP","chiefMinister":{"name":"CM of $year"},'
    '"parties":[{"code":"BJP","name":"Bharatiya Janata Party",'
    '"abbreviation":"BJP","colors":"Saffron","seats":$seats}]}';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('A year at a time, with the change since the one before', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ElectionResult.load = (_) async => ElectionResult.parse(
      '{"elections":[${_election(2022, 255)},${_election(2017, 312)}]}',
    );
    addTearDown(() => ElectionResult.load = ElectionResult.fetch);
    await tester.runAsync(() async {
      for (final w in [FontWeight.w500, FontWeight.w700, FontWeight.w800]) {
        GoogleFonts.inter(fontWeight: w);
      }
      GoogleFonts.lora(fontWeight: FontWeight.w700);
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: ElectionResultsPage(title: 'UP results', url: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CM of 2022'), findsOneWidget);
    expect(find.text('▼ 57'), findsOneWidget);
    await tester.tap(find.text('2017'));
    await tester.pumpAndSettle();
    expect(find.text('CM of 2017'), findsOneWidget);
    expect(find.text('▼ 57'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

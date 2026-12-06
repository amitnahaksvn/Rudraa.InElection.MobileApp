import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/election_seats.dart';
import 'package:in_election/features/pulse/presentation/seat_views.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('A seat can be searched for and opened', (tester) async {
    ElectionSeats.load = (_) async => ElectionSeats.parse(
      '{"year":2022,"parties":{},"seats":['
      '{"number":1,"name":"Behat","winner":"A","party":"SP","votes":134513,'
      '"margin":37880},'
      '{"number":2,"name":"Nakur","winner":"B","party":"BJP"}]}',
    );
    addTearDown(() => ElectionSeats.load = ElectionSeats.fetch);
    await tester.runAsync(() async {
      for (final w in [FontWeight.w500, FontWeight.w700, FontWeight.w800]) {
        GoogleFonts.inter(fontWeight: w);
      }
      GoogleFonts.lora(fontWeight: FontWeight.w700);
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: SeatsPage(title: 'Seats', seatsUrl: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'beh');
    await tester.pumpAndSettle();
    expect(find.text('2. Nakur'), findsNothing);
    await tester.ensureVisible(find.text('1. Behat'));
    await tester.tap(find.text('1. Behat'));
    await tester.pumpAndSettle();
    expect(find.text('Won by 37,880 votes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

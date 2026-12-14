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
  // Hidden in the app for now; the view behind it is still checked.
  setUpAll(() => PulsePage.showViewSwitch = true);
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Pulse switches between its two views, and fits a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Fonts loaded before the first layout, not part way through it.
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
    PulseEvent.load = () async => const [
      PulseEvent(
        incidentId: 'a',
        name: 'Winter Session of Parliament',
        status: 'Upcoming',
        type: 'ParliamentSession',
      ),
    ];
    addTearDown(() => PulseEvent.load = () async => const []);
    await tester.pumpWidget(const MaterialApp(home: PulsePage()));
    await _settle(tester);
    expect(find.text('Winter Session of Parliament'), findsOneWidget);

    await tester.tap(find.text('What’s Happening'));
    await _settle(tester);
    expect(find.text('Winter Session of Parliament'), findsNothing);
    expect(find.text('Upcoming Events'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });
}

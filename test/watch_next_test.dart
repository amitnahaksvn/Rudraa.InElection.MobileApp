import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:in_election/features/vitals/data/vitals_repository.dart';
import 'package:in_election/features/vitals/presentation/vitals_view.dart';
import 'package:in_election/features/watch/presentation/watch_next_view.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('A chip shows its shelf alone', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: WatchNextView(topInset: 0))),
    );
    expect(find.text('In Theatres Now'), findsOneWidget);
    expect(find.text('New on OTT'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watch-ott')));
    await tester.pump();
    expect(find.text('New on OTT'), findsOneWidget);
    expect(find.text('In Theatres Now'), findsNothing);
    expect(find.text('Pushpa 3'), findsNothing);
  });

  testWidgets('Both pages lay out on a small phone, in both themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // No place: Vitals shows its ask page, which settles; a spinner would not.
    final locate = VitalsRepository.locate;
    VitalsRepository.locate = ({required ask}) async =>
        const VitalsPlace(PlaceStatus.denied);
    addTearDown(() => VitalsRepository.locate = locate);
    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      for (final page in const [
        VitalsView(topInset: 100),
        WatchNextView(topInset: 100),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(body: page),
          ),
        );
        // Vitals' ask page breathes for ever, so it is pumped, not settled.
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }
    }
  });
}

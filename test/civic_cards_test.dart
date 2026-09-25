import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/explore/presentation/pages/elections_page.dart';
import 'package:in_election/features/schemes/domain/entities/scheme.dart';
import 'package:in_election/features/schemes/presentation/widgets/scheme_card.dart';

const election = ElectionRecord(
  id: 1,
  year: 2026,
  name: 'Example Legislative Assembly Election 2026',
  type: 'Assembly',
  status: 'Completed',
  candidateCount: 12,
  results: [
    ElectionPartyResult(partyName: 'A party with no abbreviation', seatsWon: 8),
    ElectionPartyResult(
      partyName: 'Another party',
      partyCode: 'AP',
      seatsWon: 4,
    ),
  ],
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final dark in [false, true]) {
    testWidgets(
      'election overview and breakdown fit enlarged text, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: ElectionResultCard(election: election),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('12'), findsOneWidget);
        expect(find.text('A party with no abbreviation 8'), findsOneWidget);
        expect(find.text('8 seats'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Party results (2)'));
        await tester.tap(find.text('Party results (2)'));
        await tester.pumpAndSettle();
        expect(find.text('8 seats'), findsOneWidget);
        expect(find.text('4 seats'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('missing election results remain explicit', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ElectionResultCard(
            election: ElectionRecord(
              id: 2,
              year: 2026,
              name: 'A contest',
              type: 'Assembly',
              status: 'Upcoming',
              candidateCount: 0,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Party results not yet recorded'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('scheme card reveals the full name and opens its details', (
    tester,
  ) async {
    var opened = false;
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: SchemeCard(
              scheme: const Scheme(
                id: 1,
                name: 'A public scheme with a long descriptive name',
                shortName: 'APS',
                level: 'state',
                stateName: 'Arunachal Pradesh',
                category: 'Women & Child',
                benefits: ['A useful description of the support available.'],
              ),
              colors: AppColorScheme.light,
              onTap: () => opened = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('A public scheme with a long descriptive name'),
      findsOneWidget,
    );
    expect(find.text('APS'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Benefits & eligibility'));
    expect(opened, isTrue);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/candidates/domain/entities/candidate_person.dart';
import 'package:in_election/features/candidates/presentation/pages/candidates_page.dart';

CandidatePersonContest contest(
  int id,
  int year,
  String result, {
  int? electionId,
  String type = 'Assembly',
  String seat = 'Kolathur',
  double? assets,
  int? cases,
}) => CandidatePersonContest(
  id: id,
  electionId: electionId ?? id,
  electionName: 'Tamil Nadu $year',
  electionYear: year,
  electionType: type,
  partyCode: 'DMK',
  constituencyName: seat,
  stateName: 'Tamil Nadu',
  result: result,
  isWinner: result == 'Won',
  totalAssets: assets,
  criminalCaseCount: cases,
);

CandidatePerson person(List<CandidatePersonContest> contests) =>
    CandidatePerson(
      personId: 1,
      personName: 'M. K. Stalin',
      partyCode: 'DMK',
      partyName: 'Dravida Munnetra Kazhagam',
      constituencyName: 'Kolathur',
      stateName: 'Tamil Nadu',
      contests: contests,
    );

Future<void> pumpTile(
  WidgetTester tester,
  CandidatePerson p, {
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(320, 900);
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
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: CandidatePersonTile(
            person: p,
            colors: dark ? AppColorScheme.dark : AppColorScheme.light,
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final dark in [false, true]) {
    testWidgets('one card carries every contest, dark=$dark', (tester) async {
      await pumpTile(
        tester,
        person([
          contest(3, 2026, 'Lost', assets: 97000000, cases: 0),
          contest(2, 2021, 'Won', assets: 88900000, cases: 47),
          contest(1, 2016, 'Won'),
        ]),
        dark: dark,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('M. K. Stalin'), findsOneWidget);
      expect(find.text('Election history'), findsOneWidget);
      expect(find.text('3 contests'), findsOneWidget);
      for (final year in ['2026', '2021', '2016']) {
        expect(find.text(year), findsOneWidget);
      }
      expect(find.text('Lost'), findsOneWidget);
      expect(find.text('Won'), findsNWidgets(2));
      expect(find.text('47'), findsOneWidget);
      // 2016 declared nothing: a dash, never a zero.
      expect(find.text('—'), findsNWidgets(2));
    });
  }

  testWidgets('a long record collapses behind "Show all"', (tester) async {
    await pumpTile(
      tester,
      person([for (var i = 0; i < 6; i++) contest(i, 2026 - 5 * i, 'Won')]),
    );

    expect(find.text('2001'), findsNothing);
    await tester.tap(find.text('Show all 6 elections'));
    await tester.pump();
    expect(find.text('2001'), findsOneWidget);
    expect(find.text('Show fewer'), findsOneWidget);
  });

  testWidgets('rows name the house and seat only when they differ', (
    tester,
  ) async {
    await pumpTile(
      tester,
      person([
        contest(2, 2024, 'Won', type: 'LokSabha', seat: 'Chennai Central'),
        contest(1, 2021, 'Won'),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Lok Sabha · Chennai Central'), findsOneWidget);
    expect(find.text('Assembly'), findsOneWidget);
  });

  testWidgets('two seats in one election are one year with a row per seat', (
    tester,
  ) async {
    await pumpTile(
      tester,
      person([
        contest(
          2,
          2026,
          'Won',
          electionId: 9,
          seat: 'Perambur',
          assets: 6488600000,
          cases: 2,
        ),
        contest(
          1,
          2026,
          'Won',
          electionId: 9,
          seat: 'Tiruchirappalli East',
          assets: 6488600000,
          cases: 2,
        ),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2 seats'), findsOneWidget);
    expect(find.text('2 seats · Tamil Nadu'), findsOneWidget);
    expect(find.text('Election / seat'), findsOneWidget);
    expect(find.text('Perambur'), findsOneWidget);
    expect(find.text('Tiruchirappalli East'), findsOneWidget);
    expect(find.text('Won'), findsNWidgets(2));
    // The same declaration filed for both seats is shown once.
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('seats that declared differently each show their own figures', (
    tester,
  ) async {
    await pumpTile(
      tester,
      person([
        contest(2, 2019, 'Won', electionId: 9, seat: 'Wayanad', cases: 3),
        contest(1, 2019, 'Lost', electionId: 9, seat: 'Amethi', cases: 5),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });
}

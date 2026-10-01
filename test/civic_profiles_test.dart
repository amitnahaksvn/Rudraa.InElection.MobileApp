import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/candidates/data/repositories/candidate_repository.dart';
import 'package:in_election/features/candidates/domain/entities/candidate_detail.dart';
import 'package:in_election/features/candidates/domain/entities/person_profile.dart';
import 'package:in_election/features/candidates/presentation/pages/candidate_detail_page.dart';
import 'package:in_election/features/parties/data/repositories/party_repository.dart';
import 'package:in_election/features/parties/domain/entities/party.dart';
import 'package:in_election/features/parties/domain/entities/party_detail.dart';
import 'package:in_election/features/parties/presentation/pages/party_detail_page.dart';

const candidate = CandidateDetail(
  id: 1,
  personId: 1,
  personName: 'A candidate with a long public name',
  partyName: 'A party with a long descriptive name',
  electionId: 1,
  electionName: 'Legislative Assembly Election 2026',
  electionYear: 2026,
  electionType: 'Assembly',
  constituencyId: 1,
  constituencyName: 'Example constituency',
  result: 'Won',
  isWinner: true,
  votesReceived: 234567,
  voteSharePercent: 53.8,
  highestEducation: 'Post Graduate in Political Science',
  criminalCaseCount: 2,
  totalAssets: 12500000,
  sourceUrl: 'https://example.org/record',
  affidavit: Affidavit(
    originalPdfUrl: 'https://example.org/affidavit.pdf',
    sourceName: 'Example election register',
  ),
);
const party = Party(
  id: 1,
  partyCode: 'TEST',
  name: 'Example Party for Public Representation',
  active: true,
);
const detail = PartyDetail(
  id: 1,
  partyCode: 'TEST',
  name: 'Example Party for Public Representation',
  active: true,
  lokSabhaSeatsCurrentCount: 12,
  rajyaSabhaSeatsCurrentCount: 4,
  totalMembersMillion: 3,
  currentPresident: 'Example president',
  officialWebsite: 'https://example.org',
  description: 'A description of the party and its history.',
);

class CandidateRepo extends CandidateRepository {
  CandidateRepo({this.failFirst = false}) : super(const ApiClient());
  final bool failFirst;
  int attempts = 0;
  @override
  Future<CandidateDetail> getCandidate(int id) async {
    if (++attempts == 1 && failFirst) throw Exception('offline');
    return candidate;
  }

  @override
  Future<PersonProfile> getPerson(int id) async => const PersonProfile(
    id: 1,
    fullName: 'A candidate with a long public name',
    slug: 'candidate',
    bioShort: 'Public service and electoral record.',
  );
}

class PartyRepo extends PartyRepository {
  PartyRepo({this.failFirst = false}) : super(const ApiClient());
  final bool failFirst;
  int attempts = 0;
  @override
  Future<PartyDetail> getPartyDetail(String code) async {
    if (++attempts == 1 && failFirst) throw Exception('offline');
    return detail;
  }
}

Widget app(Widget page, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: page,
);
void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  // A candidate whose declared-case count no source ever stated. The API sends null and the page
  // must say so rather than fall back to zero: "0 cases" beside a name reads as exoneration, and
  // the whole point of the nullable count is to keep "none recorded" apart from "none".
  test('an unstated criminal-case count is not zero', () {
    final unknown = CandidateDetail.fromJson({
      'id': 1,
      'personId': 1,
      'personName': 'X',
      'electionId': 1,
      'electionName': 'E',
      'electionYear': 2024,
      'constituencyId': 1,
      'constituencyName': 'C',
      'result': 'Won',
    });
    expect(unknown.criminalCaseCount, isNull);
    expect(unknown.seriousCriminalCaseCount, isNull);
    expect(unknown.hasCriminalRecord, isFalse);

    final none = CandidateDetail.fromJson({
      'id': 1,
      'personId': 1,
      'personName': 'X',
      'electionId': 1,
      'electionName': 'E',
      'electionYear': 2024,
      'constituencyId': 1,
      'constituencyName': 'C',
      'result': 'Won',
      'criminalCaseCount': 0,
    });
    expect(none.criminalCaseCount, 0);
    expect(none.hasCriminalRecord, isFalse);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'candidate tabs retain missing case information, without Sources, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          app(
            CandidateDetailPage(candidateId: 1, repository: CandidateRepo()),
            dark: dark,
            scale: 1.3,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The page is titled with the candidate's name, shown once.
        expect(find.text(candidate.personName), findsOneWidget);
        expect(find.text('Candidate record'), findsNothing);
        // On a small phone at large text the tabs start below the fold:
        // bring them up, then into view along their own row.
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Declarations'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Declarations'));
        await tester.pumpAndSettle();
        // Past the hero and the figures, to the criminal cases.
        await tester.dragUntilVisible(
          find.textContaining('2 cases declared;'),
          find.byType(NestedScrollView),
          const Offset(0, -150),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('2 cases declared;'), findsOneWidget);
        expect(
          find.text('No criminal cases declared in the affidavit.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
        // The Sources tab is hidden for now.
        expect(find.text('Sources'), findsNothing);
        expect(find.byType(Tab), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets("the overview carries the person's public profile", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(CandidateDetailPage(candidateId: 1, repository: CandidateRepo())),
    );
    await tester.pumpAndSettle();
    // No button to a page of its own, and no tab of its own.
    expect(find.text('View public profile'), findsNothing);
    expect(find.text('Profile'), findsNothing);
    // Their biography is in About, and their electoral history closes the
    // page.
    for (final text in [
      'Public service and electoral record.',
      'ELECTORAL HISTORY',
    ]) {
      await tester.dragUntilVisible(
        find.text(text),
        find.byType(NestedScrollView),
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('candidate load failure can be retried', (tester) async {
    final repo = CandidateRepo(failFirst: true);
    await tester.pumpWidget(
      app(CandidateDetailPage(candidateId: 1, repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(repo.attempts, 2);
    expect(find.text(candidate.personName), findsOneWidget);
  });
  testWidgets('party retry restores essential facts without detailed tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = PartyRepo(failFirst: true);
    await tester.pumpWidget(
      app(PartyDetailPage(party: party, repository: repo), scale: 1.3),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Retry profile'));
    await tester.tap(find.text('Retry profile'));
    await tester.pumpAndSettle();
    expect(repo.attempts, 2);
    expect(find.text('Follow'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Example president'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('30.0 lakh'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

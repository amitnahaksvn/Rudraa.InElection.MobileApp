import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/domain/entities/user_profile.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:in_election/features/profile/presentation/pages/profile_edit_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/explore/presentation/pages/elections_page.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';
import 'package:in_election/features/map/presentation/widgets/india_map.dart';
import 'package:in_election/features/candidates/data/repositories/candidate_repository.dart';
import 'package:in_election/features/candidates/domain/entities/person_profile.dart';
import 'package:in_election/features/candidates/presentation/pages/person_profile_page.dart';
import 'package:in_election/features/settings/presentation/pages/terms_page.dart';

class ElectionsFixture extends ElectionRepository {
  ElectionsFixture() : super(const ApiClient());
  @override
  Future<List<ElectionRecord>> getElections() async => const [
    ElectionRecord(
      id: 1,
      year: 2024,
      name: 'General election 2024',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 20,
    ),
    ElectionRecord(
      id: 3,
      year: 2024,
      name: 'Lok Sabha By-elections November 2024',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 5,
    ),
    ElectionRecord(
      id: 2,
      year: 2025,
      name: 'Assembly election 2025',
      type: 'Assembly',
      status: 'Completed',
      candidateCount: 20,
    ),
  ];
}

class MapFixture extends MapRepository {
  MapFixture() : super(const ApiClient());
  final houses = <String?>[];
  @override
  Future<List<int>> getYears({String? house}) async {
    houses.add(house);
    return [2024, 2019];
  }

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async {
    houses.add(house);
    return [
      StateGovernment(
        stateCode: 'OD',
        stateName: 'Odisha',
        electionYear: year ?? 2024,
        electionName: 'General election',
        rulingPartySeatsWon: 10,
        rulingPartyName: 'Example party',
        results: [
          for (var i = 0; i < 20; i++)
            StatePartyResult(partyName: 'Party $i', seatsWon: 1),
        ],
      ),
    ];
  }
}

class PersonFixture extends CandidateRepository {
  PersonFixture() : super(const ApiClient());
  @override
  Future<PersonProfile> getPerson(int id) async => const PersonProfile(
    id: 1,
    fullName: 'A leader with a long public name',
    slug: 'leader',

    bioShort: 'Public service and electoral record.',
  );
}

Widget app(Widget page, {bool dark = false}) => MaterialApp(
  key: ValueKey(page.runtimeType),
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: const TextScaler.linear(1.3)),
    child: child!,
  ),
  home: page,
);

class ProfileFixture extends ProfileRepository {
  ProfileFixture() : super(const ApiClient());
  @override
  Future<UserProfile> loadProfile() async => UserProfile(
    firstName: 'First',
    lastName: 'Last',
    dateOfBirth: DateTime(1990, 1, 1),
    twitter: 'existing-x',
    instagram: 'existing-instagram',
    youtube: 'existing-youtube',
    facebook: 'existing-facebook',
  );
  @override
  Future<UserProfile> saveProfile(UserProfile profile) async => profile;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('Simplified profile edits preserve hidden social fields', (
    tester,
  ) async {
    final cubit = ProfileCubit(ProfileFixture());
    await cubit.load();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: app(const ProfileEditPage(), dark: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(3));
    await tester.enterText(find.byType(TextField).first, 'Updated');
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppBar),
            matching: find.byType(TextButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(cubit.state.profile.firstName, 'Updated');
    expect(cubit.state.profile.twitter, 'existing-x');
    expect(cubit.state.profile.instagram, 'existing-instagram');
    expect(cubit.state.profile.youtube, 'existing-youtube');
    expect(cubit.state.profile.facebook, 'existing-facebook');
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'Release civic pages fit narrow phones with large text, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final map = MapFixture();
        for (final page in [
          const ExplorePage(),
          ElectionsPage(repository: ElectionsFixture()),
          PoliticalMapPage(
            repository: map,
            electionRepository: ElectionsFixture(),
            loadShapes: () async => const [
              StateShape('Odisha', [
                [
                  Offset(80, 20),
                  Offset(85, 20),
                  Offset(85, 25),
                  Offset(80, 25),
                ],
              ]),
            ],
          ),
          PersonProfilePage(personId: 1, repository: PersonFixture()),
          const TermsPage(),
        ]) {
          await tester.pumpWidget(app(page, dark: dark));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '${page.runtimeType}');
          if (page is ExplorePage) {
            await tester.scrollUntilVisible(
              find.text('India General Elections'),
              200,
            );
            expect(find.text('Check my eligibility'), findsNothing);
            expect(find.text('Manifesto tracker'), findsNothing);
            expect(find.text('Government schemes'), findsNothing);
            expect(find.text('Political funding'), findsNothing);
            expect(find.text('India General Elections'), findsOneWidget);
          }
          if (page is ElectionsPage) {
            expect(find.text('General election 2024'), findsOneWidget);
            expect(find.text('Assembly election 2025'), findsNothing);
            expect(find.text('Assembly'), findsNothing);
            expect(
              find.text('Lok Sabha By-elections November 2024'),
              findsNothing,
            );
          }
          if (page is PoliticalMapPage) {
            expect(map.houses.every((h) => h == 'lok_sabha'), isTrue);
            expect(find.text('Assembly'), findsNothing);
            // The buttons beside the map step through the elections.
            await tester.ensureVisible(find.byTooltip('Previous election'));
            await tester.tap(find.byTooltip('Previous election'));
            await tester.pumpAndSettle();
            expect(find.text('Overall Results (2019)'), findsOneWidget);
            await tester.tap(find.byTooltip('Next election'));
            await tester.pumpAndSettle();
            expect(find.text('Overall Results (2024)'), findsOneWidget);
            // The one state in the fixture fills the map; tap it.
            await tester.ensureVisible(find.byType(IndiaMap));
            await tester.pumpAndSettle();
            await tester.tap(find.byType(IndiaMap));
            await tester.pumpAndSettle();
            expect(find.text('Largest party: Example party'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/parties/data/repositories/party_repository.dart';
import 'package:in_election/features/parties/domain/entities/party.dart';

class _Elections extends ElectionRepository {
  _Elections() : super(const ApiClient());

  static const _results = [
    ElectionPartyResult(partyName: 'Bharatiya Janata Party', seatsWon: 240),
    ElectionPartyResult(partyName: 'Indian National Congress', seatsWon: 99),
    ElectionPartyResult(partyName: 'Samajwadi Party', seatsWon: 37),
    ElectionPartyResult(
      partyName: 'All India Trinamool Congress',
      seatsWon: 29,
    ),
    ElectionPartyResult(partyName: 'Dravida Munnetra Kazhagam', seatsWon: 22),
  ];

  @override
  Future<List<ElectionRecord>> getElections() async => const [
    ElectionRecord(
      id: 1,
      year: 2019,
      name: 'General election 2019',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 20,
      results: _results,
    ),
    ElectionRecord(
      id: 2,
      year: 2024,
      name: 'General election 2024',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 20,
      results: _results,
    ),
  ];
}

class _States extends MapRepository {
  _States() : super(const ApiClient());

  @override
  Future<List<int>> getYears({String? house}) async => [2024, 2019];

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async => [
    for (final name in ['Uttar Pradesh', 'Odisha', 'Kerala'])
      StateGovernment(
        stateCode: name.substring(0, 2).toUpperCase(),
        stateName: name,
        electionYear: year ?? 2024,
        electionName: 'General election',
        rulingPartySeatsWon: 10,
        rulingPartyName: 'Bharatiya Janata Party',
      ),
  ];
}

class _Parties extends PartyRepository {
  _Parties() : super(const ApiClient());

  @override
  Future<List<Party>> getParties() async => const [];
}

// The page's height on each: the screen less the menu and the bottom inset,
// with the status bar the page sits under.
const _devices = {
  'an iPad (the iPhone window)': (Size(375, 579), 24.0),
  'an iPhone SE': (Size(375, 603), 20.0),
  'an iPhone 13 mini': (Size(375, 714), 50.0),
  'an iPhone 17 / 17 Pro / 18 Pro': (Size(402, 776), 62.0),
  'an iPhone 14 Plus': (Size(428, 828), 47.0),
  'a 360x800 Android phone': (Size(360, 688), 32.0),
  'a Pixel 7': (Size(393, 785), 40.0),
};

Finder _type(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> show(WidgetTester tester, Size size, double top) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // In the page's own fonts from the first frame: the cards side by side
    // are made one height by measuring their text.
    await tester.runAsync(() async {
      for (final w in [
        FontWeight.w400,
        FontWeight.w600,
        FontWeight.w700,
        FontWeight.w800,
      ]) {
        GoogleFonts.publicSans(fontWeight: w);
      }
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.only(top: top),
            viewPadding: EdgeInsets.only(top: top),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: PoliticalMapPage(
          repository: _States(),
          electionRepository: _Elections(),
          partyRepository: _Parties(),
          // Stand-ins for the outline of India: the page's layout does not
          // depend on the shapes it draws.
          loadShapes: () async => const [
            StateShape('Uttar Pradesh', [
              [Offset(78, 24), Offset(84, 24), Offset(84, 30), Offset(78, 30)],
            ]),
            StateShape('Kerala', [
              [Offset(75, 8), Offset(77, 8), Offset(77, 12), Offset(75, 12)],
            ]),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: device, value: (size, top)) in _devices.entries) {
    testWidgets('On $device the map is one screen, the cards side by side', (
      tester,
    ) async {
      await show(tester, size, top);
      expect(tester.takeException(), isNull);
      expect(_type('_BottomCards'), findsOneWidget);
      // Nothing scrolls: the iPad's window, an iPhone SE and a 360pt Android
      // used to get a page twice their height, the results below the fold.
      expect(find.byType(SingleChildScrollView), findsNothing);
      final results = tester.getRect(_type('_Results'));
      final year = tester.getRect(_type('_YearCard'));
      expect(year.top, results.top);
      expect(year.left, greaterThan(results.right));
      expect(results.bottom, lessThanOrEqualTo(size.height));
      expect(
        tester.getRect(_type('_MapPanel')).height,
        greaterThanOrEqualTo(150),
      );
      // As tall as the taller card's content, and no taller: a line that
      // measured two lines on a narrow phone once added an empty band under
      // both.
      double content(String type) {
        final box = tester.renderObject<RenderBox>(_type(type));
        return box
            .getDryLayout(BoxConstraints(maxWidth: box.size.width))
            .height;
      }

      expect(
        results.height,
        moreOrLessEquals(
          content('_Results') > content('_YearCard')
              ? content('_Results')
              : content('_YearCard'),
          epsilon: 1,
        ),
      );
    });
  }

  testWidgets('At large text sizes the page scrolls rather than squeezes', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await show(tester, const Size(375, 603), 20);
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });
}

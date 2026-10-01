import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/explore/presentation/pages/elections_page.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';

const _years = [2014, 2019, 2024];

class _Elections extends ElectionRepository {
  _Elections() : super(const ApiClient());
  @override
  Future<List<ElectionRecord>> getElections() async => [
    for (final y in _years)
      ElectionRecord(
        id: y,
        year: y,
        name: 'General election $y',
        type: 'LokSabha',
        status: 'Completed',
        candidateCount: 1,
      ),
  ];
}

class _Map extends MapRepository {
  _Map() : super(const ApiClient());
  @override
  Future<List<int>> getYears({String? house}) async => _years;

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async => const [];
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('the map opens on the election it is asked for', (tester) async {
    await phone(tester);
    Widget map(int? year) => MaterialApp(
      home: PoliticalMapPage(
        key: ValueKey(year),
        initialYear: year,
        repository: _Map(),
        electionRepository: _Elections(),
        loadShapes: () async => const [
          StateShape('Odisha', [
            [Offset(80, 20), Offset(85, 20), Offset(85, 25), Offset(80, 25)],
          ]),
        ],
      ),
    );
    await tester.pumpWidget(map(2019));
    await tester.pumpAndSettle();
    expect(find.text('Overall Results (2019)'), findsOneWidget);

    // With none asked for, or one it does not have, the latest.
    for (final year in [null, 1900]) {
      await tester.pumpWidget(map(year));
      await tester.pumpAndSettle();
      expect(find.text('Overall Results (2024)'), findsOneWidget);
    }
  });

  testWidgets("a tile's map button opens the map on that election", (
    tester,
  ) async {
    await phone(tester);
    await tester.pumpWidget(
      MaterialApp(home: ElectionsPage(repository: _Elections())),
    );
    await tester.pumpAndSettle();
    // One on every tile; the list is newest first.
    expect(find.text('Show on map'), findsWidgets);
    await tester.ensureVisible(find.text('General election 2019'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('General election 2019'),
          matching: find.byType(ElectionResultCard),
        ),
        matching: find.text('Show on map'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<PoliticalMapPage>(find.byType(PoliticalMapPage))
          .initialYear,
      2019,
    );
  });
}

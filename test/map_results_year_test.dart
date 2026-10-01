import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';
import 'package:in_election/features/map/presentation/widgets/india_map.dart';

class _Elections extends ElectionRepository {
  _Elections(this.year) : super(const ApiClient());
  final int year;
  @override
  Future<List<ElectionRecord>> getElections() async => [
    ElectionRecord(
      id: 1,
      year: year,
      name: 'General election',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 1,
    ),
  ];
}

/// Answers as the API does: each unit's latest result up to the year asked.
class _Map extends MapRepository {
  _Map(this.year, this.rows) : super(const ApiClient());
  final int year;
  final List<StateGovernment> rows;
  @override
  Future<List<int>> getYears({String? house}) async => [year];
  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async => rows;
}

StateGovernment _row(String state, int year, String party) => StateGovernment(
  stateCode: state,
  stateName: state,
  electionYear: year,
  electionName: 'Lok Sabha',
  rulingPartySeatsWon: 1,
  rulingPartyName: party,
  results: [StatePartyResult(partyName: party, seatsWon: 1)],
);

const _square = [
  [Offset(74, 12), Offset(78, 12), Offset(78, 18), Offset(74, 18)],
];

Future<void> _open(
  WidgetTester tester, {
  required int year,
  required String shape,
  required List<StateGovernment> rows,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: PoliticalMapPage(
        repository: _Map(year, rows),
        electionRepository: _Elections(year),
        loadShapes: () async => [StateShape(shape, _square)],
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byType(IndiaMap));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a state shows this election, not an older one under an old '
      'name', (tester) async {
    // Karnataka was Mysore until 1973; the API still returns Mysore's last
    // result alongside Karnataka's.
    await _open(
      tester,
      year: 2024,
      shape: 'Karnataka',
      rows: [
        _row('Karnataka', 2024, 'This year party'),
        _row('Mysore', 1971, 'Old party'),
      ],
    );
    expect(find.text('Largest party: This year party'), findsOneWidget);
    expect(find.text('Largest party: Old party'), findsNothing);
  });

  testWidgets('a state with only an older result has none this year', (
    tester,
  ) async {
    await _open(
      tester,
      year: 1989,
      shape: 'Assam',
      rows: [_row('Assam', 1984, 'Old party')],
    );
    expect(find.textContaining('Largest party'), findsNothing);
  });

  testWidgets('Daman and Diu shows the result kept under the merged '
      'territory', (tester) async {
    await _open(
      tester,
      year: 2019,
      shape: 'Daman and Diu',
      rows: [
        _row('Dadra and Nagar Haveli and Daman and Diu', 2019, 'Merged party'),
        _row('Daman and Diu', 1991, 'Old party'),
      ],
    );
    expect(find.text('Largest party: Merged party'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';

class _Elections extends ElectionRepository {
  _Elections() : super(const ApiClient());
  @override
  Future<List<ElectionRecord>> getElections() async => const [
    ElectionRecord(
      id: 1,
      year: 2024,
      name: 'General election 2024',
      type: 'LokSabha',
      status: 'Completed',
      candidateCount: 1,
      results: [
        ElectionPartyResult(partyName: 'Bharatiya Janata Party', seatsWon: 240),
      ],
    ),
  ];
}

class _Map extends MapRepository {
  _Map() : super(const ApiClient());
  @override
  Future<List<int>> getYears({String? house}) async => [2024];

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async => const [];
}

void main() {
  testWidgets('tapping anywhere on either bottom card opens the details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: PoliticalMapPage(
          repository: _Map(),
          electionRepository: _Elections(),
          loadShapes: () async => const [
            StateShape('Odisha', [
              [Offset(80, 20), Offset(85, 20), Offset(85, 25), Offset(80, 25)],
            ]),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PRIME MINISTER'), findsNothing);

    // On the Prime Minister's name, well away from the details button.
    await tester.tap(find.text('Narendra Modi'));
    await tester.pumpAndSettle();
    expect(find.text('PRIME MINISTER'), findsOneWidget);
    expect(find.text('General election 2024'), findsOneWidget);

    // The button still opens the same details.
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(find.text('PRIME MINISTER'), findsNothing);
    await tester.tap(find.byTooltip('View details'));
    await tester.pumpAndSettle();
    expect(find.text('PRIME MINISTER'), findsOneWidget);

    // Anywhere on the Overall Results card opens the details too...
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(find.text('PRIME MINISTER'), findsNothing);
    // ...but with the results only, no Prime Minister.
    await tester.tap(find.text('Overall Results (2024)'));
    await tester.pumpAndSettle();
    expect(find.text('General election 2024'), findsOneWidget);
    expect(find.text('PRIME MINISTER'), findsNothing);
  });
}

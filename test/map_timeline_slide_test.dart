import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';

const _years = [2009, 2014, 2019, 2024];

class _Elections extends ElectionRepository {
  _Elections() : super(const ApiClient());
  @override
  Future<List<ElectionRecord>> getElections() async => [
    for (final y in _years)
      ElectionRecord(
        id: y,
        year: y,
        name: 'General election',
        type: 'LokSabha',
        status: 'Completed',
        candidateCount: 1,
      ),
  ];
}

/// Notes which years' state results were asked for.
class _RecordingMap extends MapRepository {
  _RecordingMap() : super(const ApiClient());
  final asked = <int>[];

  @override
  Future<List<int>> getYears({String? house}) async => _years;

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async {
    asked.add(year!);
    return const [];
  }
}

void main() {
  testWidgets('sliding along the timeline travels through the years', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final map = _RecordingMap();
    await tester.pumpWidget(
      MaterialApp(
        home: PoliticalMapPage(
          repository: map,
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
    expect(find.text('Overall Results (2024)'), findsOneWidget);
    expect(map.asked, [2024]);

    final timeline = tester.getRect(
      find.bySemanticsLabel(RegExp('^Election year')),
    );
    // From the newest election, at the right, across to the oldest.
    final finger = await tester.startGesture(
      Offset(timeline.right - 22, timeline.center.dy),
    );
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-30, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // The page keeps up with the finger...
    expect(find.text('Overall Results (2009)'), findsOneWidget);
    // ...without fetching the years it only passed over.
    expect(map.asked, [2024]);

    await finger.up();
    await tester.pumpAndSettle();
    expect(map.asked, [2024, 2009]);
    expect(find.text('Overall Results (2009)'), findsOneWidget);

    // Tapping a year still works.
    await tester.tapAt(Offset(timeline.right - 22, timeline.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('Overall Results (2024)'), findsOneWidget);
  });
}

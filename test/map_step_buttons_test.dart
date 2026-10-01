import 'dart:async';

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
  Future<List<ElectionRecord>> getElections() async => [
    for (final y in [2019, 2024])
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

/// Holds each year's state results back until the test releases them.
class _SlowMap extends MapRepository {
  _SlowMap() : super(const ApiClient());
  final pending = <int, Completer<List<StateGovernment>>>{};

  @override
  Future<List<int>> getYears({String? house}) async => [2024, 2019];

  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) => (pending[year!] = Completer()).future;
}

void main() {
  testWidgets('the pressed step button shows it is loading, then recovers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final map = _SlowMap();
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
    await tester.pump();
    await tester.pump();
    map.pending[2024]!.complete(const []);
    await tester.pumpAndSettle();

    Finder spinnerIn(String tooltip) => find.descendant(
      of: find.byTooltip(tooltip),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(spinnerIn('Previous election'), findsNothing);

    await tester.tap(find.byTooltip('Previous election'));
    await tester.pump(const Duration(milliseconds: 300));
    // Only the button that was pressed is busy.
    expect(spinnerIn('Previous election'), findsOneWidget);
    expect(spinnerIn('Next election'), findsNothing);
    // ...and swells in a pulse while it waits.
    await tester.pump(const Duration(milliseconds: 200));
    double scaleOf(String tooltip) => tester
        .widget<ScaleTransition>(
          find
              .ancestor(
                of: find.byTooltip(tooltip),
                matching: find.byType(ScaleTransition),
              )
              .first,
        )
        .scale
        .value;
    expect(scaleOf('Previous election'), greaterThan(1.0));
    expect(scaleOf('Next election'), 1.0);

    map.pending[2019]!.complete(const []);
    await tester.pumpAndSettle();
    expect(spinnerIn('Previous election'), findsNothing);
    expect(find.text('Overall Results (2019)'), findsOneWidget);
    expect(scaleOf('Previous election'), 1.0);
  });
}

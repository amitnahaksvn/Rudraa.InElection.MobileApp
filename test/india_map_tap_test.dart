import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/presentation/widgets/india_map.dart';

void main() {
  testWidgets('a tap beside a tiny island still selects it', (tester) async {
    String? tapped;
    // A large mainland and a speck of an island far from it.
    const shapes = [
      StateShape('Mainland', [
        [Offset(80, 10), Offset(90, 10), Offset(90, 30), Offset(80, 30)],
      ]),
      StateShape('Lakshadweep', [
        [Offset(70, 20), Offset(70.02, 20), Offset(70.02, 20.02)],
      ]),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: IndiaMap(
              shapes: shapes,
              colorOf: (_) => Colors.blue,
              onTapState: (n) => tapped = n,
            ),
          ),
        ),
      ),
    );
    // The island is the map's westernmost point, midway down: at the left
    // edge of the drawn map, half way down. Tap a few points beside it.
    final box = tester.getRect(find.byType(IndiaMap));
    await tester.tapAt(Offset(box.left + 18, box.center.dy + 5));
    expect(tapped, 'lakshadweep');
  });
}

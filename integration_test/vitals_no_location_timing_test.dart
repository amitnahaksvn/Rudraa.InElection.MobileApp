// How long the Vitals page takes to show its location ask on a phone whose
// location is not shared:
//
//   xcrun simctl privacy <device> revoke location <bundle id>
//   flutter test integration_test/vitals_no_location_timing_test.dart -d <device>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/vitals/presentation/vitals_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('time to the location ask', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final clock = Stopwatch()..start();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 110))),
    );
    var shown = false;
    while (clock.elapsed < const Duration(seconds: 40)) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Make Vitals Yours').evaluate().isNotEmpty) {
        shown = true;
        break;
      }
    }
    // ignore: avoid_print
    print('TIMING ask shown=$shown after ${clock.elapsedMilliseconds} ms');
    expect(shown, isTrue);
  });
}

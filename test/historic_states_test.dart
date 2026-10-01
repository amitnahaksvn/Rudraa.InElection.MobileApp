import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/map/data/historic_states.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/presentation/widgets/india_map.dart';

const _elections = [
  1951, 1957, 1962, 1967, 1971, 1977, 1980, 1984, 1989, //
  1991, 1996, 1998, 1999, 2004, 2009, 2014, 2019, 2024,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<StateShape> today;
  setUpAll(() async => today = await loadIndiaStates());

  Set<String> names(int year) =>
      statesForElection(today, year).map((s) => s.name).toSet();

  test('the outline file has every state and territory, with Lakshadweep', () {
    expect(today.length, 37);
    expect(today.map((s) => s.name), contains('Lakshadweep'));
  });

  test('states are drawn as they stood at each election', () {
    // Ladakh left Jammu and Kashmir after the 2019 election.
    expect(names(2019), isNot(contains('Ladakh')));
    expect(names(2024), contains('Ladakh'));
    // Telangana, and the three states of November 2000.
    expect(names(2009), isNot(contains('Telangana')));
    expect(names(2014), contains('Telangana'));
    expect(names(1999), isNot(contains('Jharkhand')));
    expect(names(2004), containsAll(['Jharkhand', 'Chhattisgarh']));
    // Goa, Daman and Diu were one territory until 1987.
    expect(names(1984), contains('Goa, Daman and Diu'));
    expect(names(1989), containsAll(['Goa', 'Daman and Diu']));
    // Sikkim joined India in 1975; Haryana left Punjab in 1966.
    expect(names(1971), isNot(contains('Sikkim')));
    expect(names(1977), contains('Sikkim'));
    expect(names(1962), isNot(contains('Haryana')));
    expect(names(1967), contains('Haryana'));
    // Bombay State, and 1951's Madras and Hyderabad.
    expect(names(1957), contains('Bombay'));
    expect(names(1962), containsAll(['Maharashtra', 'Gujarat']));
    expect(names(1951), containsAll(['Madras', 'Hyderabad', 'Bombay']));
    expect(names(1951), isNot(contains('Andhra Pradesh')));
  });

  test('no state is drawn twice or lost in any year', () {
    for (final year in _elections) {
      final drawn = statesForElection(today, year);
      final seen = <String>{};
      for (final s in drawn) {
        expect(seen.add(s.name), isTrue, reason: '$year draws ${s.name} twice');
        expect(s.rings, isNotEmpty, reason: '$year ${s.name}');
      }
    }
    // Today's map is the outline file itself, bar the 2020 merger.
    expect(statesForElection(today, 2024).length, today.length - 1);
  });

  testWidgets('the map draws and takes taps for every election year', (
    tester,
  ) async {
    for (final year in _elections) {
      final shapes = statesForElection(today, year);
      String? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 380,
              height: 420,
              child: IndiaMap(
                shapes: shapes,
                colorOf: (_) => Colors.blue,
                // Stripe every other state, to paint both kinds.
                hatchOf: (n) => n.length.isEven,
                onTapState: (n) => tapped = n,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$year');
      // The middle of the map is always inside some state.
      await tester.tap(find.byType(IndiaMap));
      expect(tapped, isNotNull, reason: '$year');
    }
  });
}

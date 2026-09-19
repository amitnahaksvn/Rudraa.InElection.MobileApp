import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/widgets/civic_directory.dart';
import 'package:in_election/features/manifesto/domain/entities/manifesto.dart';
import 'package:in_election/features/schemes/domain/entities/scheme.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  Widget directory(CivicLoader<String> load) => MaterialApp(
    home: CivicDirectory<String>(
      title: 'Records',
      subtitle: 'Browse',
      searchHint: 'Search',
      emptyMessage: 'Try again',
      load: load,
      itemBuilder: (_, item, _) => Text(item),
    ),
  );

  testWidgets('a stale response cannot replace a newer search', (tester) async {
    final old = Completer<List<String>>(), latest = Completer<List<String>>();
    await tester.pumpWidget(
      directory((query, _, _, _) => query.isEmpty ? old.future : latest.future),
    );
    await tester.enterText(find.byType(TextField), 'new');
    await tester.pump(const Duration(milliseconds: 350));
    latest.complete(['New result']);
    await tester.pumpAndSettle();
    old.complete(['Old result']);
    await tester.pumpAndSettle();
    expect(find.text('New result'), findsOneWidget);
    expect(find.text('Old result'), findsNothing);
  });

  testWidgets('a failed replacement search does not show previous results', (
    tester,
  ) async {
    await tester.pumpWidget(
      directory((query, _, _, _) async {
        if (query.isNotEmpty) throw Exception('offline');
        return ['Previous result'];
      }),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'new');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Previous result'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('pagination appends records with the correct offset', (
    tester,
  ) async {
    final offsets = <int>[];
    await tester.pumpWidget(
      directory((_, _, offset, limit) async {
        offsets.add(offset);
        return offset == 0
            ? List.generate(limit, (i) => 'Record $i')
            : ['Last record'];
      }),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Load more'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(offsets, [0, 40]);
    expect(find.text('Load more'), findsNothing);
    expect(find.text('Last record'), findsOneWidget);
  });

  test('BPL unknown, yes and no remain distinct in requests', () {
    expect(const EligibilityAnswers().toJson()['isBpl'], isNull);
    expect(const EligibilityAnswers().toJson()['includeNotEligible'], isTrue);
    expect(const EligibilityAnswers(isBpl: true).toJson()['isBpl'], isTrue);
    expect(const EligibilityAnswers(isBpl: false).toJson()['isBpl'], isFalse);
  });

  test('malformed progress cannot overflow a progress indicator', () {
    expect(Promise.fromJson({'progressPercent': 180}).progressPercent, 100);
    expect(Promise.fromJson({'progressPercent': -20}).progressPercent, 0);
  });
}

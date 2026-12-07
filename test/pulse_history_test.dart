import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/pulse/data/election_outlook.dart';
import 'package:in_election/features/pulse/data/election_results.dart';

void main() {
  test('Every results file reads, newest first, with the house adding up', () {
    final files = Directory(
      'docs/election-results',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
    expect(files, hasLength(5));
    for (final file in files) {
      final results = ElectionResult.parse(file.readAsStringSync());
      final years = [for (final r in results) r.year];
      expect(years.toSet(), hasLength(years.length), reason: file.path);
      expect(years, [...years]..sort((a, b) => b - a), reason: file.path);
      for (final r in results) {
        final reason = '${file.path} ${r.year}';
        expect(
          r.parties.fold(0, (sum, p) => sum + p.seats),
          lessThanOrEqualTo(r.totalSeats),
          reason: reason,
        );
        expect(r.party(r.governmentParty), isNotNull, reason: reason);
        expect(r.majority, r.totalSeats ~/ 2 + 1, reason: reason);
      }
    }
  });

  test('Every manifesto names its date, its source and its promises', () {
    final manifestos = [
      for (final file in Directory(
        'docs/election-results',
      ).listSync().whereType<File>())
        if (file.path.endsWith('.json'))
          ...ElectionOutlook.parse(file.readAsStringSync()).manifestos,
    ];
    expect(manifestos, hasLength(5));
    for (final m in manifestos) {
      expect(m.releasedOn, isNotNull, reason: m.party);
      expect(m.url, startsWith('https://'), reason: m.party);
      expect(m.points, isNotEmpty, reason: m.party);
    }
  });
}

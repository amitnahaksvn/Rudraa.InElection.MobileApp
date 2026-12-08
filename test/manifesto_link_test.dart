import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/pulse/data/manifesto_link.dart';

void main() {
  const id = '6aa6ab90ae38b6b1a37bce07';

  test('A shared link comes back to the same election', () {
    expect(ManifestoLink.incidentIdOf(ManifestoLink.share(id)), id);
    expect(ManifestoLink.incidentIdOf(Uri.parse('civix://manifesto/$id')), id);
    expect(ManifestoLink.idOfFile('https://x/y/$id.json'), id);
  });

  test('Other links are not manifesto links', () {
    for (final link in [
      'civix://article/$id',
      'https://app.civixapp.in/a/$id',
      'https://app.civixapp.in/m/nonsense',
      'ftp://app.civixapp.in/m/$id',
    ]) {
      expect(ManifestoLink.incidentIdOf(Uri.parse(link)), isNull, reason: link);
    }
  });
}

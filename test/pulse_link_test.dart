import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/pulse/data/pulse_link.dart';

void main() {
  const id = '6afb6744dd6f0ff7c88a096c';

  test('A shared link comes back to the same topic', () {
    expect(PulseLink.share(id).toString(), 'https://app.civixapp.in/p/$id');
    expect(PulseLink.incidentIdOf(PulseLink.share(id)), id);
    expect(PulseLink.incidentIdOf(Uri.parse('civix://pulse/$id')), id);
  });

  test('Other links are not Pulse links', () {
    for (final link in [
      'civix://article/$id',
      'civix://manifesto/$id',
      'https://app.civixapp.in/a/$id',
      'https://app.civixapp.in/m/$id',
      'https://app.civixapp.in/p/nonsense',
      'https://app.civixapp.in/p/$id/extra',
      'ftp://app.civixapp.in/p/$id',
    ]) {
      expect(PulseLink.incidentIdOf(Uri.parse(link)), isNull, reason: link);
    }
  });
}

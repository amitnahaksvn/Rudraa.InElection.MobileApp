import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/pulse/data/election_parties.dart';
import 'package:in_election/features/pulse/data/election_results.dart';

class _Client extends ApiClient {
  @override
  Future<dynamic> get(String path) async => [
    for (final (i, code) in ['AAA', 'BJP', 'SP'].indexed)
      {'id': i, 'partyCode': code, 'name': 'Party $code'},
  ];
}

void main() {
  test('Only the election\'s parties', () async {
    final parties = await ElectionParties([
      'SP',
      'BJP',
      'GONE',
    ], client: _Client()).getParties();
    expect(parties.map((p) => p.partyCode), ['BJP', 'SP']);
  });

  test('Past results are read newest first', () {
    String election(int year) =>
        '{"year":$year,"totalSeats":40,"majority":21,"largestParty":"BJP",'
        '"governmentParty":"BJP","chiefMinister":{"name":"N"},"parties":'
        '[{"code":"BJP","name":"B","abbreviation":"BJP","seats":20}]}';
    final results = ElectionResult.parse(
      '{"elections":[${election(2012)},${election(2022)}]}',
    );
    expect(results.map((r) => r.year), [2022, 2012]);
    expect(results.first.party('BJP')!.seats, 20);
    expect(results.first.party('SP'), isNull);
  });
}

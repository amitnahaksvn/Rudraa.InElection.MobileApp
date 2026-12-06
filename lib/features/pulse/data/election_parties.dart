import '../../../core/network/api_client.dart';
import '../../parties/data/repositories/party_repository.dart';
import '../../parties/domain/entities/party.dart';
import 'election_results.dart';

/// The party list narrowed to the parties contesting one election, with the
/// seats each won in the state's last elections.
class ElectionParties extends PartyRepository {
  final Set<String> codes;
  final String? resultsUrl;
  List<ElectionResult> _results = const [];

  ElectionParties(
    Iterable<String> codes, {
    this.resultsUrl,
    ApiClient client = const ApiClient(),
  }) : codes = codes.toSet(),
       super(client);

  @override
  Future<List<Party>> getParties() async {
    if (resultsUrl case final url?) {
      try {
        _results = await ElectionResult.load(url);
      } catch (_) {
        // The parties are still worth showing without their past seats.
      }
    }
    return [
      for (final party in await super.getParties())
        if (codes.contains(party.partyCode)) party,
    ];
  }

  /// The party's seats in each of the last three elections, newest first; null
  /// where the file has no figure for it.
  List<({int year, int? seats})> history(Party party) => [
    for (final result in _results.take(3))
      (year: result.year, seats: result.party(party.partyCode)?.seats),
  ];
}

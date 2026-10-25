import '../../../../core/network/api_client.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/party_detail.dart';
import '../../../../core/localization/news_language.dart';

class PartyRepository {
  final ApiClient _client;
  const PartyRepository(this._client);

  Future<List<Party>> getParties() async {
    final data =
        await _client.get(withNewsLanguage('/api/PartyMasters'))
            as List<dynamic>;
    final parties = <Party>[];
    for (final j in data) {
      // Skip any individual malformed record rather than failing the whole list.
      try {
        parties.add(Party.fromJson(j as Map<String, dynamic>));
      } catch (_) {}
    }
    return parties;
  }

  Future<Party> getParty(String partyCode) async {
    final data =
        await _client.get(withNewsLanguage('/api/PartyMasters/$partyCode'))
            as Map<String, dynamic>;
    return Party.fromJson(data);
  }

  Future<PartyDetail> getPartyDetail(String partyCode) async {
    final data =
        await _client.get(
              withNewsLanguage('/api/PartyMasters/$partyCode/detail'),
            )
            as Map<String, dynamic>;
    return PartyDetail.fromJson(data);
  }
}

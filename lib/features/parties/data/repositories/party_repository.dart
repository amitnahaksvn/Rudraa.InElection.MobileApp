import '../../../../core/network/api_client.dart';
import '../../domain/entities/party.dart';

class PartyRepository {
  final ApiClient _client;
  const PartyRepository(this._client);

  Future<List<Party>> getParties() async {
    final data = await _client.get('/api/PartyMasters') as List<dynamic>;
    return data
        .map((j) => Party.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<Party> getParty(String partyCode) async {
    final data =
        await _client.get('/api/PartyMasters/$partyCode') as Map<String, dynamic>;
    return Party.fromJson(data);
  }
}

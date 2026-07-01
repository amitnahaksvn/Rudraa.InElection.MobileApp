import '../../../../core/network/api_client.dart';
import '../../domain/entities/state_government.dart';

class MapRepository {
  final ApiClient _client;
  const MapRepository(this._client);

  Future<List<StateGovernment>> getStateGovernments() async {
    final data = await _client.get('/api/StateGovernments') as List<dynamic>;
    return data
        .map((j) => StateGovernment.fromJson(j as Map<String, dynamic>))
        .toList();
  }
}

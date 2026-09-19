import '../../../core/network/api_client.dart';
import '../domain/entities/manifesto.dart';

class ManifestoRepository {
  final ApiClient _client;
  const ManifestoRepository(this._client);

  Future<List<Manifesto>> getManifestos({
    String? level,
    String? stateCode,
    String? partyCode,
  }) async {
    final params = <String>[
      if (level != null) 'level=${Uri.encodeQueryComponent(level)}',
      if (stateCode != null) 'stateCode=${Uri.encodeQueryComponent(stateCode)}',
      if (partyCode != null) 'partyCode=${Uri.encodeQueryComponent(partyCode)}',
    ];
    final path =
        '/api/Manifestos${params.isEmpty ? '' : '?${params.join('&')}'}';
    final data = await _client.get(path) as List<dynamic>;
    return data
        .map((j) => Manifesto.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<int> submitQuestion(
    int manifestoId,
    String question, {
    String? askedBy,
  }) async {
    final id = await _client.post('/api/Manifestos/$manifestoId/questions', {
      'question': question,
      'askedBy': askedBy,
    });
    return id as int;
  }
}

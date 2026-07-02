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
      if (level != null) 'level=$level',
      if (stateCode != null) 'stateCode=$stateCode',
      if (partyCode != null) 'partyCode=$partyCode',
    ];
    final path =
        '/api/Manifestos${params.isEmpty ? '' : '?${params.join('&')}'}';
    final data = await _client.get(path) as List<dynamic>;
    return data
        .map((j) => Manifesto.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<void> submitQuestion(int manifestoId, String question,
      {String? askedBy}) async {
    await _client.post(
      '/api/Manifestos/$manifestoId/questions',
      {'question': question, 'askedBy': askedBy},
    );
  }
}

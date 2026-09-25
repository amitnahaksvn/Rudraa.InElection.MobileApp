import '../../../core/network/api_client.dart';
import '../domain/entities/scheme.dart';

class SchemeRepository {
  final ApiClient _client;
  const SchemeRepository(this._client);

  Future<List<Scheme>> getSchemes({
    String? level,
    String? stateCode,
    String? category,
  }) async {
    final params = <String>[
      if (level != null) 'level=${Uri.encodeQueryComponent(level)}',
      if (stateCode != null) 'stateCode=${Uri.encodeQueryComponent(stateCode)}',
      if (category != null) 'category=${Uri.encodeQueryComponent(category)}',
    ];
    final path = '/api/Schemes${params.isEmpty ? '' : '?${params.join('&')}'}';
    final data = await _client.get(path) as List<dynamic>;
    return data.map((j) => Scheme.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<EligibilityResult> checkEligibility(EligibilityAnswers answers) async {
    final data =
        await _client.post('/api/Schemes/check', answers.toJson())
            as Map<String, dynamic>;
    return EligibilityResult.fromJson(data);
  }
}

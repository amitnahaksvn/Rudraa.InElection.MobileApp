import '../../../../core/network/api_client.dart';
import '../../domain/entities/state_government.dart';

class MapRepository {
  final ApiClient _client;
  const MapRepository(this._client);

  /// Election results change when an election is counted, not by the hour.
  static const _cacheFor = Duration(minutes: 30);

  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async {
    final params = <String>[
      if (year != null) 'year=$year',
      if (house != null) 'house=$house',
    ];
    final path =
        '/api/StateGovernments${params.isEmpty ? '' : '?${params.join('&')}'}';
    final data =
        await _client.getPublic(path, cacheFor: _cacheFor) as List<dynamic>;
    return data
        .map((j) => StateGovernment.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  /// Distinct election years available for the year selector (newest first).
  Future<List<int>> getYears({String? house}) async {
    final path =
        '/api/StateGovernments/years${house == null ? '' : '?house=$house'}';
    final data =
        await _client.getPublic(path, cacheFor: _cacheFor) as List<dynamic>;
    return data.map((e) => e as int).toList();
  }
}

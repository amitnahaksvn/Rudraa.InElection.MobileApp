import '../../../../core/network/api_client.dart';
import '../../domain/entities/candidate_detail.dart';
import '../../domain/entities/candidate_summary.dart';
import '../../domain/entities/person_profile.dart';

class CandidateRepository {
  final ApiClient _client;
  const CandidateRepository(this._client);

  /// Search / filter candidatures. All filters are optional and combine (AND).
  Future<List<CandidateSummary>> getCandidates({
    int? electionId,
    int? constituencyId,
    int? partyId,
    int? personId,
    String? search,
    int? limit,
  }) async {
    final params = <String, String>{
      if (electionId != null) 'electionId': '$electionId',
      if (constituencyId != null) 'constituencyId': '$constituencyId',
      if (partyId != null) 'partyId': '$partyId',
      if (personId != null) 'personId': '$personId',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (limit != null) 'limit': '$limit',
    };
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    final data = await _client.get('/api/Candidates$query') as List<dynamic>;
    final out = <CandidateSummary>[];
    for (final j in data) {
      try {
        out.add(CandidateSummary.fromJson(j as Map<String, dynamic>));
      } catch (_) {}
    }
    return out;
  }

  Future<CandidateDetail> getCandidate(int id) async {
    final data = await _client.get('/api/Candidates/$id') as Map<String, dynamic>;
    return CandidateDetail.fromJson(data);
  }

  Future<PersonProfile> getPerson(int id) async {
    final data = await _client.get('/api/Persons/$id') as Map<String, dynamic>;
    return PersonProfile.fromJson(data);
  }
}

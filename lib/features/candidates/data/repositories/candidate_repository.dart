import '../../../../core/network/api_client.dart';
import '../../domain/entities/candidate_detail.dart';
import '../../domain/entities/candidate_person.dart';
import '../../domain/entities/candidate_summary.dart';
import '../../domain/entities/person_profile.dart';
import '../../../../core/localization/news_language.dart';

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
    int offset = 0,
    bool? winnersOnly,
  }) async {
    final params = <String, String>{
      if (electionId != null) 'electionId': '$electionId',
      if (constituencyId != null) 'constituencyId': '$constituencyId',
      if (partyId != null) 'partyId': '$partyId',
      if (personId != null) 'personId': '$personId',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (limit != null) 'limit': '$limit',
      'offset': '$offset',
      if (winnersOnly != null) 'winnersOnly': '$winnersOnly',
    };
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    final data =
        await _client.get(withNewsLanguage('/api/Candidates$query'))
            as List<dynamic>;
    return data
        .map((j) => CandidateSummary.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  /// Search candidates across every election, one result per person, each
  /// carrying their full election history.
  Future<List<CandidatePerson>> getCandidatePeople({
    String? search,
    int? limit,
    int offset = 0,
    bool? winnersOnly,
  }) async {
    final params = <String, String>{
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (limit != null) 'limit': '$limit',
      'offset': '$offset',
      if (winnersOnly != null) 'winnersOnly': '$winnersOnly',
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final data =
        await _client.get(withNewsLanguage('/api/Candidates/people?$query'))
            as List<dynamic>;
    return data
        .map((j) => CandidatePerson.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<CandidateDetail> getCandidate(int id) async {
    final data =
        await _client.get(withNewsLanguage('/api/Candidates/$id'))
            as Map<String, dynamic>;
    return CandidateDetail.fromJson(data);
  }

  Future<PersonProfile> getPerson(int id) async {
    final data =
        await _client.get(withNewsLanguage('/api/Persons/$id'))
            as Map<String, dynamic>;
    return PersonProfile.fromJson(data);
  }
}

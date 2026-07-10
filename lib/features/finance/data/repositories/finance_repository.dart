import '../../../../core/network/api_client.dart';
import '../../domain/entities/donor_detail.dart';
import '../../domain/entities/donor_summary.dart';
import '../../domain/entities/party_finance.dart';

class FinanceRepository {
  final ApiClient _client;
  const FinanceRepository(this._client);

  Future<PartyFinance> getPartyFinance(String partyCode) async {
    final data = await _client.get('/api/PartyMasters/$partyCode/finance')
        as Map<String, dynamic>;
    return PartyFinance.fromJson(data);
  }

  /// List / search donors, ordered by total recorded contribution (server-side).
  Future<List<DonorSummary>> getDonors({String? search, int? limit}) async {
    final params = <String, String>{
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (limit != null) 'limit': '$limit',
    };
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    final data = await _client.get('/api/Donors$query') as List<dynamic>;
    final out = <DonorSummary>[];
    for (final j in data) {
      try {
        out.add(DonorSummary.fromJson(j as Map<String, dynamic>));
      } catch (_) {}
    }
    return out;
  }

  Future<DonorDetail> getDonor(int id) async {
    final data = await _client.get('/api/Donors/$id') as Map<String, dynamic>;
    return DonorDetail.fromJson(data);
  }
}

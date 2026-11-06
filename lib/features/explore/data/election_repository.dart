import '../../../core/network/api_client.dart';
import '../domain/election.dart';

class ElectionRepository {
  final ApiClient client;
  const ElectionRepository(this.client);
  Future<List<ElectionRecord>> getElections() async =>
      (await client.getPublic(
                '/api/Elections',
                cacheFor: const Duration(minutes: 30),
              )
              as List)
          .map((j) => ElectionRecord.fromJson(j as Map<String, dynamic>))
          .toList();
}

import '../../../../core/network/api_client.dart';

class AuthRepository {
  final ApiClient _client;
  const AuthRepository(this._client);

  Future<void> requestOtp(String phoneNumber) async {
    await _client.post('/auth/otp/request', {'phoneNumber': phoneNumber});
  }

  Future<String> verifyOtp(String phoneNumber, String code) async {
    final data = await _client.post('/auth/otp/verify', {
      'phoneNumber': phoneNumber,
      'code': code,
    });
    return data['token'] as String;
  }
}

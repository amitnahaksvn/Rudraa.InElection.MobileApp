import '../../../../core/network/api_client.dart';

class AuthRepository {
  final ApiClient _client;
  const AuthRepository(this._client);

  Future<void> requestOtp(String phoneNumber) async {
    await _client.post('/auth/otp/request', {'phoneNumber': phoneNumber});
  }

  Future<SignIn> verifyOtp(String phoneNumber, String code) async {
    final data = await _client.post('/auth/otp/verify', {
      'phoneNumber': phoneNumber,
      'code': code,
    });
    return SignIn(
      token: data['token'] as String,
      refreshToken: data['refreshToken'] as String?,
      refreshExpiresAt: DateTime.tryParse(
        data['refreshTokenExpiresAt'] as String? ?? '',
      ),
    );
  }

  /// Ends this device's sign-in on the API, so its refresh token stops working.
  Future<void> logout(String refreshToken) async {
    await _client.post('/auth/logout', {'refreshToken': refreshToken});
  }
}

/// What a verified code returns. The refresh token is what renews the access
/// token without another SMS; an API from before refresh tokens sends none.
class SignIn {
  final String token;
  final String? refreshToken;
  final DateTime? refreshExpiresAt;

  const SignIn({required this.token, this.refreshToken, this.refreshExpiresAt});
}

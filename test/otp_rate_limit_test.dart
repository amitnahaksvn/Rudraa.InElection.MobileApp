import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_event.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_state.dart';

AuthBloc authAnswering(int status) => AuthBloc(
  AuthRepository(
    ApiClient(
      transport: MockClient(
        (request) async => http.Response(
          '{"title":"Too many attempts. Try again in a few minutes."}',
          status,
        ),
      ),
    ),
  ),
);

Future<String?> errorAfter(AuthBloc auth, AuthEvent event) async {
  final failed = auth.stream.firstWhere(
    (state) => state.status == AuthStatus.error,
  );
  auth.add(event);
  return (await failed).errorMessage;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
  });

  test('A rate-limited code request asks the reader to wait', () async {
    final auth = authAnswering(429);
    addTearDown(auth.close);

    final message = await errorAfter(
      auth,
      const AuthPhoneSubmitted('+919876543210'),
    );

    expect(message, contains('wait a few minutes'));
  });

  test('A rate-limited code check is not reported as a wrong code', () async {
    final auth = authAnswering(429);
    addTearDown(auth.close);

    final message = await errorAfter(
      auth,
      const AuthOtpSubmitted('+919876543210', '123456'),
    );

    expect(message, contains('wait a few minutes'));
    expect(message, isNot(contains('Invalid OTP')));
  });

  test('A refused code is still reported as a wrong code', () async {
    final auth = authAnswering(400);
    addTearDown(auth.close);

    final message = await errorAfter(
      auth,
      const AuthOtpSubmitted('+919876543210', '123456'),
    );

    expect(message, 'Invalid OTP. Please try again.');
  });
}

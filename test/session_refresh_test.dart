import 'dart:convert';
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

String jwt(String id, {bool expired = false}) {
  final claims = {
    'sub': id,
    'unique_name': '+919876543210',
    'exp':
        DateTime.now()
            .add(Duration(hours: expired ? -1 : 1))
            .millisecondsSinceEpoch ~/
        1000,
  };
  return 'header.${base64Url.encode(utf8.encode(jsonEncode(claims)))}.signature';
}

final later = DateTime.now().toUtc().add(const Duration(days: 60));

http.Response renewed(String token, String refreshToken) => http.Response(
  jsonEncode({
    'token': token,
    'refreshToken': refreshToken,
    'refreshTokenExpiresAt': later.toIso8601String(),
  }),
  200,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
  });

  test(
    'An expired access token is renewed before the request is sent',
    () async {
      final stale = jwt('reader', expired: true);
      final fresh = jwt('reader');
      await TokenStorage.save(
        stale,
        refreshToken: 'r1',
        refreshExpiresAt: later,
      );
      var refreshes = 0;
      final api = ApiClient(
        transport: MockClient((request) async {
          if (request.url.path == '/auth/token/refresh') {
            refreshes++;
            expect(jsonDecode(request.body), {'refreshToken': 'r1'});
            expect(request.headers['Authorization'], isNull);
            return renewed(fresh, 'r2');
          }
          expect(request.headers['Authorization'], 'Bearer $fresh');
          return http.Response('{"ok":true}', 200);
        }),
      );

      expect(TokenStorage.isAuthenticated, isTrue);
      expect(await api.get('/api/NewsInteractions/state'), {'ok': true});
      expect(refreshes, 1);
      expect(TokenStorage.token, fresh);
      expect(TokenStorage.refreshToken, 'r2');
      expect(TokenStorage.phoneNumber, '+919876543210');
    },
  );

  test('A refused token is renewed once and the request retried', () async {
    final old = jwt('reader');
    final fresh = jwt('reader');
    await TokenStorage.save(
      '$old.x',
      refreshToken: 'r1',
      refreshExpiresAt: later,
    );
    final api = ApiClient(
      transport: MockClient((request) async {
        if (request.url.path == '/auth/token/refresh')
          return renewed(fresh, 'r2');
        return request.headers['Authorization'] == 'Bearer $fresh'
            ? http.Response('{"ok":true}', 200)
            : http.Response('', 401);
      }),
    );

    expect(await api.get('/api/Users/me'), {'ok': true});
    expect(TokenStorage.token, fresh);
  });

  test('Requests made together share one refresh', () async {
    await TokenStorage.save(
      jwt('reader', expired: true),
      refreshToken: 'r1',
      refreshExpiresAt: later,
    );
    final fresh = jwt('reader');
    var refreshes = 0;
    final api = ApiClient(
      transport: MockClient((request) async {
        if (request.url.path == '/auth/token/refresh') {
          refreshes++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return renewed(fresh, 'r2');
        }
        return http.Response('{}', 200);
      }),
    );

    await Future.wait([api.get('/a'), api.get('/b'), api.get('/c')]);

    // A second refresh with r1 would look like a stolen token to the API.
    expect(refreshes, 1);
  });

  test('An ended sign-in signs the reader out', () async {
    await TokenStorage.save(
      jwt('reader', expired: true),
      refreshToken: 'r1',
      refreshExpiresAt: later,
    );
    final api = ApiClient(
      transport: MockClient((request) async => http.Response('', 401)),
    );

    await expectLater(
      api.get('/api/Users/me'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );
    expect(TokenStorage.isAuthenticated, isFalse);
    expect(TokenStorage.sessionExpired, isTrue);
    expect(TokenStorage.refreshToken, isNull);
  });

  test('Being offline while renewing keeps the reader signed in', () async {
    final token = jwt('reader');
    await TokenStorage.save(token, refreshToken: 'r1', refreshExpiresAt: later);
    final api = ApiClient(
      transport: MockClient((request) async {
        if (request.url.path == '/auth/token/refresh') {
          throw http.ClientException('offline');
        }
        return http.Response('', 401);
      }),
    );

    await expectLater(api.get('/api/Users/me'), throwsA(isA<ApiException>()));
    expect(TokenStorage.token, token);
    expect(TokenStorage.refreshToken, 'r1');
    expect(TokenStorage.sessionExpired, isFalse);
  });

  test('Renewing is not a change of account', () async {
    await TokenStorage.save(
      jwt('reader', expired: true),
      refreshToken: 'r1',
      refreshExpiresAt: later,
    );
    final before = TokenStorage.changes.value;
    final api = ApiClient(
      transport: MockClient((request) async {
        if (request.url.path == '/auth/token/refresh') {
          return renewed(jwt('reader'), 'r2');
        }
        return http.Response('{}', 200);
      }),
    );

    await api.get('/api/NewsInteractions/state');

    // Listeners reload the account's data on a change; a renewal needs none.
    expect(TokenStorage.changes.value, before);
  });

  test(
    'A renewable sign-in survives a restart; an ended one does not',
    () async {
      final expiredAccess = jwt('reader', expired: true);
      SharedPreferences.setMockInitialValues({
        'auth_token': expiredAccess,
        'auth_refresh': 'r1',
        'auth_refresh_expires': later.toIso8601String(),
      });
      await TokenStorage.init();
      expect(TokenStorage.isAuthenticated, isTrue);
      expect(TokenStorage.needsRefresh, isTrue);

      SharedPreferences.setMockInitialValues({
        'auth_token': expiredAccess,
        'auth_refresh': 'r1',
        'auth_refresh_expires': DateTime.now()
            .toUtc()
            .subtract(const Duration(days: 1))
            .toIso8601String(),
      });
      await TokenStorage.init();
      expect(TokenStorage.isAuthenticated, isFalse);
      expect(TokenStorage.sessionExpired, isTrue);
    },
  );

  test(
    'Signing in keeps the refresh token; logging out ends it on the API',
    () async {
      final token = jwt('reader');
      String? loggedOut;
      final api = ApiClient(
        transport: MockClient((request) async {
          if (request.url.path == '/auth/otp/verify') {
            return http.Response(
              jsonEncode({
                'token': token,
                'refreshToken': 'r1',
                'refreshTokenExpiresAt': later.toIso8601String(),
              }),
              200,
            );
          }
          if (request.url.path == '/auth/logout') {
            loggedOut = jsonDecode(request.body)['refreshToken'] as String;
            return http.Response('', 204);
          }
          return http.Response('{}', 200);
        }),
      );
      final auth = AuthBloc(AuthRepository(api));
      addTearDown(auth.close);

      final signedIn = auth.stream.firstWhere(
        (state) => state.status == AuthStatus.authenticated,
      );
      auth.add(const AuthOtpSubmitted('+919876543210', '123456'));
      await signedIn;
      expect(TokenStorage.refreshToken, 'r1');

      final signedOut = auth.stream.firstWhere(
        (state) => state.status == AuthStatus.unauthenticated,
      );
      auth.add(const AuthLogoutRequested());
      await signedOut;
      await Future<void>.delayed(Duration.zero);

      expect(TokenStorage.isAuthenticated, isFalse);
      expect(loggedOut, 'r1');
    },
  );
}

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/auth_repository.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import 'auth_event.dart';
import 'auth_state.dart';
import '../../../../core/localization/app_localizations.dart';

/// The API answers 429 once a number or connection has asked for, or tried,
/// too many codes. Saying so matters: "Invalid OTP" would have people retry a
/// correct code, and every retry is refused until the limit passes.
String get _tooManyAttempts => tr(
  'Too many attempts. Please wait a few minutes and try again.',
);

bool _isRateLimited(Object error) =>
    error is ApiException && error.statusCode == 429;

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repo;

  AuthBloc(this._repo)
    : super(
        TokenStorage.isAuthenticated
            ? AuthState.authenticated(
                TokenStorage.token!,
                phoneNumber: TokenStorage.phoneNumber,
              )
            : AuthState.initial(),
      ) {
    on<AuthPhoneSubmitted>(_onPhoneSubmitted);
    on<AuthOtpSubmitted>(_onOtpSubmitted);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthDevBypassRequested>(_onDevBypass);
    on<AuthSessionInvalidated>((event, emit) => emit(AuthState.initial()));
    TokenStorage.changes.addListener(_sessionChanged);
  }

  Future<void> _onDevBypass(
    AuthDevBypassRequested event,
    Emitter<AuthState> emit,
  ) async {
    // Preview browsing never creates an authenticated account.
    await TokenStorage.clear();
    emit(AuthState.initial());
  }

  Future<void> _onPhoneSubmitted(
    AuthPhoneSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: AuthStatus.loading,
        phoneNumber: event.phoneNumber,
      ),
    );
    try {
      await _repo.requestOtp(event.phoneNumber);
      emit(state.copyWith(status: AuthStatus.otpSent));
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _isRateLimited(e)
              ? _tooManyAttempts
              : tr('Could not send OTP. Check the number and try again.'),
        ),
      );
    }
  }

  Future<void> _onOtpSubmitted(
    AuthOtpSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.verifying));
    try {
      final signIn = await _repo.verifyOtp(event.phoneNumber, event.code);
      await TokenStorage.save(
        signIn.token,
        phoneNumber: event.phoneNumber,
        refreshToken: signIn.refreshToken,
        refreshExpiresAt: signIn.refreshExpiresAt,
      );
      emit(
        AuthState.authenticated(signIn.token, phoneNumber: event.phoneNumber),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _isRateLimited(e)
              ? _tooManyAttempts
              : tr('Invalid OTP. Please try again.'),
        ),
      );
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final refreshToken = TokenStorage.refreshToken;
    await TokenStorage.clear();
    emit(AuthState.initial());
    // Signed out here at once; the API is told so the token can't be reused,
    // and an offline phone just leaves it to expire.
    if (refreshToken != null) {
      unawaited(_repo.logout(refreshToken).catchError((Object _) {}));
    }
  }

  void _sessionChanged() {
    if (!TokenStorage.isAuthenticated && !isClosed) {
      add(const AuthSessionInvalidated());
    }
  }

  @override
  Future<void> close() {
    TokenStorage.changes.removeListener(_sessionChanged);
    return super.close();
  }
}

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/auth_repository.dart';
import '../../../../core/storage/token_storage.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repo;

  AuthBloc(this._repo)
      : super(
          TokenStorage.isAuthenticated
              ? AuthState.authenticated(TokenStorage.token!)
              : AuthState.initial(),
        ) {
    on<AuthPhoneSubmitted>(_onPhoneSubmitted);
    on<AuthOtpSubmitted>(_onOtpSubmitted);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthDevBypassRequested>(_onDevBypass);
  }

  Future<void> _onDevBypass(
    AuthDevBypassRequested event,
    Emitter<AuthState> emit,
  ) async {
    // Debug-only: enter the app with a placeholder token. Public endpoints
    // (parties, map, manifestos, schemes) ignore it; auth-only calls fall back
    // gracefully. Never surfaced in release builds.
    await TokenStorage.save('dev-bypass-token');
    emit(AuthState.authenticated('dev-bypass-token'));
  }

  Future<void> _onPhoneSubmitted(
    AuthPhoneSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      status: AuthStatus.loading,
      phoneNumber: event.phoneNumber,
    ));
    try {
      await _repo.requestOtp(event.phoneNumber);
      emit(state.copyWith(status: AuthStatus.otpSent));
    } catch (e) {
      emit(state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Could not send OTP. Check the number and try again.',
      ));
    }
  }

  Future<void> _onOtpSubmitted(
    AuthOtpSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.verifying));
    try {
      final token = await _repo.verifyOtp(event.phoneNumber, event.code);
      await TokenStorage.save(token);
      emit(AuthState.authenticated(token));
    } catch (e) {
      emit(state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Invalid OTP. Please try again.',
      ));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await TokenStorage.clear();
    emit(AuthState.initial());
  }
}

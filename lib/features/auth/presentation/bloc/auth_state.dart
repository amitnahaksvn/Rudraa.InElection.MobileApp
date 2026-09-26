import 'package:equatable/equatable.dart';

enum AuthStatus {
  unauthenticated,
  loading,
  otpSent,
  verifying,
  authenticated,
  error,
}

class AuthState extends Equatable {
  final AuthStatus status;
  final String? phoneNumber;
  final String? token;
  final String? errorMessage;

  const AuthState({
    required this.status,
    this.phoneNumber,
    this.token,
    this.errorMessage,
  });

  factory AuthState.initial() =>
      const AuthState(status: AuthStatus.unauthenticated);

  factory AuthState.authenticated(String token, {String? phoneNumber}) =>
      AuthState(
        status: AuthStatus.authenticated,
        token: token,
        phoneNumber: phoneNumber,
      );

  AuthState copyWith({
    AuthStatus? status,
    String? phoneNumber,
    String? token,
    String? errorMessage,
  }) => AuthState(
    status: status ?? this.status,
    phoneNumber: phoneNumber ?? this.phoneNumber,
    token: token ?? this.token,
    errorMessage: errorMessage ?? this.errorMessage,
  );

  @override
  List<Object?> get props => [status, phoneNumber, token, errorMessage];
}

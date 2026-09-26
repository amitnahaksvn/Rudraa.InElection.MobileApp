import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthPhoneSubmitted extends AuthEvent {
  final String phoneNumber;
  const AuthPhoneSubmitted(this.phoneNumber);

  @override
  List<Object?> get props => [phoneNumber];
}

class AuthOtpSubmitted extends AuthEvent {
  final String phoneNumber;
  final String code;
  const AuthOtpSubmitted(this.phoneNumber, this.code);

  @override
  List<Object?> get props => [phoneNumber, code];
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Debug-only shortcut to enter the app without a live OTP (used when testing
/// on a simulator that can't receive an SMS). Gated behind `kDebugMode` in the UI.
class AuthDevBypassRequested extends AuthEvent {
  const AuthDevBypassRequested();
}

class AuthSessionInvalidated extends AuthEvent {
  const AuthSessionInvalidated();
  @override
  List<Object?> get props => [];
}

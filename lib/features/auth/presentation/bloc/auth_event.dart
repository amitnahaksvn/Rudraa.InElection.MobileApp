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

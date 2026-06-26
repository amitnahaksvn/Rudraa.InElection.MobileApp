import 'package:equatable/equatable.dart';
import '../../domain/entities/party.dart';

enum PartyStatus { initial, loading, loaded, error }

class PartyState extends Equatable {
  final PartyStatus status;
  final List<Party> parties;
  final String? errorMessage;

  const PartyState({
    required this.status,
    this.parties = const [],
    this.errorMessage,
  });

  factory PartyState.initial() =>
      const PartyState(status: PartyStatus.initial);

  PartyState copyWith({
    PartyStatus? status,
    List<Party>? parties,
    String? errorMessage,
  }) =>
      PartyState(
        status: status ?? this.status,
        parties: parties ?? this.parties,
        errorMessage: errorMessage ?? this.errorMessage,
      );

  @override
  List<Object?> get props => [status, parties, errorMessage];
}

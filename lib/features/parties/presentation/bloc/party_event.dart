import 'package:equatable/equatable.dart';

abstract class PartyEvent extends Equatable {
  const PartyEvent();

  @override
  List<Object?> get props => [];
}

class PartiesLoadRequested extends PartyEvent {
  const PartiesLoadRequested();
}

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/party_repository.dart';
import 'party_event.dart';
import 'party_state.dart';
import '../../../../core/localization/app_localizations.dart';

class PartyBloc extends Bloc<PartyEvent, PartyState> {
  final PartyRepository _repo;

  PartyBloc(this._repo) : super(PartyState.initial()) {
    on<PartiesLoadRequested>(_onLoad);
  }

  Future<void> _onLoad(
    PartiesLoadRequested event,
    Emitter<PartyState> emit,
  ) async {
    emit(state.copyWith(status: PartyStatus.loading));
    try {
      final parties = await _repo.getParties();
      emit(state.copyWith(status: PartyStatus.loaded, parties: parties));
    } catch (e) {
      emit(
        state.copyWith(
          status: PartyStatus.error,
          errorMessage: tr('Failed to load parties. Please try again.'),
        ),
      );
    }
  }
}

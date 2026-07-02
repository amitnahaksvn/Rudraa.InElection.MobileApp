import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../storage/onboarding_storage.dart';

/// Holds the app's active [Locale] above `MaterialApp` so switching language
/// anywhere (onboarding picker *or* in-app Settings) rebuilds the whole tree.
///
/// The chosen code is persisted through [OnboardingStorage] — the same store
/// the onboarding flow already uses — so it survives restarts and the pre-auth
/// gate keeps working unchanged.
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(Locale(OnboardingStorage.languageCode));

  String get languageCode => state.languageCode;

  Future<void> setLanguage(String code) async {
    await OnboardingStorage.setLanguage(code);
    emit(Locale(code));
  }
}

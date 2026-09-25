import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Holds the app's active [Locale] above `MaterialApp`.
///
/// The app is locked to English: the onboarding/Settings language pickers are
/// still visible, but [setLanguage] is a no-op so no stored or selected
/// language can change what actually renders.
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(const Locale('en'));

  String get languageCode => state.languageCode;

  Future<void> setLanguage(String code) async {}
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'app_localizations.dart';
import 'remote_strings.dart';
import '../notifications/push_notifications.dart';

import '../storage/onboarding_storage.dart';

/// Holds the app's active [Locale] above `MaterialApp`, starting from the
/// language saved in [OnboardingStorage].
///
/// One choice drives both the labels and the news: the repositories read the
/// same stored language for `?lang=`, so whatever re-fetches after a change
/// (the feed is reloaded by its listener) arrives in the new language.
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(Locale(OnboardingStorage.languageCode)) {
    AppLocalizations.current = AppLocalizations(state);
  }

  String get languageCode => state.languageCode;

  Future<void> setLanguage(String code) async {
    final previous = OnboardingStorage.language;
    await OnboardingStorage.setLanguage(code);
    // Its labels as the API last corrected them, and its alerts in it.
    unawaited(RemoteStrings.refresh(OnboardingStorage.languageCode));
    unawaited(PushNotifications.languageChanged(previous));
    final next = Locale(OnboardingStorage.languageCode);
    Intl.defaultLocale = next.languageCode;
    AppLocalizations.current = AppLocalizations(next);
    if (next != state) emit(next);
  }
}

import 'package:flutter/material.dart';
import 'app_strings.dart';

/// Minimal in-house localization. We deliberately avoid the codegen-based
/// `flutter gen-l10n` pipeline here — the app only needs a flat key→string
/// lookup that a [LocaleCubit] can swap at runtime, and this keeps translations
/// in a single readable Dart map ([kTranslations]).
class AppLocalizations {
  final Locale locale;
  const AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// Locales we ship. Order matches the onboarding picker.
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
    Locale('gu'),
    Locale('ta'),
    Locale('bn'),
    Locale('te'),
    Locale('kn'),
  ];

  /// Look up [key] for the active locale, falling back to English (and finally
  /// to the key itself so a missing string is obvious in the UI rather than
  /// crashing).
  String t(String key) {
    final table = kTranslations[locale.languageCode];
    return table?[key] ?? kTranslations['en']![key] ?? key;
  }

  /// Convenience for interpolation: `l.f('schemes.matched', {'n': '3'})`.
  String f(String key, Map<String, String> params) {
    var out = t(key);
    params.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales
          .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

/// Terse accessor so widgets can write `context.l10n.t('key')`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

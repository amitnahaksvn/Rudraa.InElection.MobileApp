import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../storage/onboarding_storage.dart';
import 'app_strings.dart';
import 'remote_strings.dart';

/// Minimal in-house localization. We deliberately avoid the codegen-based
/// `flutter gen-l10n` pipeline here — the app only needs a flat key→string
/// lookup that a [LocaleCubit] can swap at runtime, and this keeps translations
/// in readable Dart maps ([kTranslations]).
///
/// A key is either a dotted name (`settings.language`) or, for most labels, the
/// English text itself (`context.'Load more stories'`). English keys need
/// no English table, and a string a language has not translated yet still
/// reads as English rather than as a key.
class AppLocalizations {
  final Locale locale;
  const AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// The locales offered: the languages on the pickers, in their order
  /// ([OnboardingStorage.languages]), which the API can add to.
  static List<Locale> get supportedLocales => [
    for (final language in OnboardingStorage.languages) Locale(language.code),
  ];

  /// The active strings, for code that has no [BuildContext] (a time label
  /// built in a model). Widgets use `context.tr` so they rebuild on a change.
  static AppLocalizations current = const AppLocalizations(Locale('en'));

  /// Look up [key] for the active locale: the API's correction first (see
  /// [RemoteStrings]), then the table the app ships, then English, and finally
  /// the key itself so a missing string is obvious in the UI rather than
  /// crashing.
  String t(String key) {
    final code = locale.languageCode;
    return RemoteStrings.lookup(code, key) ??
        kTranslations[code]?[key] ??
        RemoteStrings.lookup('en', key) ??
        kTranslations['en']![key] ??
        key;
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
  // Any language: one the API adds has its labels from there.
  bool isSupported(Locale locale) => true;

  @override
  // Synchronous, so a language change shows on the very next frame.
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations.current = AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

/// Terse accessor so widgets can write `context.l10n.t('key')`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// [english] in the active language: `context.'Load more stories'`.
  String tr(String english) => l10n.t(english);

  /// [english] with `{name}` placeholders filled in after translation:
  /// `context.trf('{n} sources', {'n': '3'})`.
  String trf(String english, Map<String, String> params) =>
      l10n.f(english, params);
}

/// [english] in the active language, for code without a [BuildContext].
String tr(String english) => AppLocalizations.current.t(english);

/// [english] with `{name}` placeholders filled in, without a [BuildContext].
String trf(String english, Map<String, String> params) =>
    AppLocalizations.current.f(english, params);

/// Marks every widget under [context] for a rebuild, as a language change
/// needs: labels read through [tr] do not depend on [Localizations], so nothing
/// else would ask them to. State is kept; every label is read again.
///
/// This is also the ONLY thing that refreshes a `const`-rooted subtree (see
/// `_AuthGate` in app.dart): a plain ancestor `setState` skips a `const` child
/// outright, so onboarding (behind `const _AuthGate()`) depends on this walk
/// reaching all the way down - confirmed live, Nov 2026: making this stop at
/// AnimatedSwitcher to fix a cosmetic duplicate-frame glitch (see git history)
/// silently broke the onboarding language grid never picking up the API's
/// fuller language list. Keep this unconditional; fix that glitch elsewhere.
void relabelAll(BuildContext context) {
  if (!context.mounted) return;
  void mark(Element element) {
    element.markNeedsBuild();
    element.visitChildren(mark);
  }

  (context as Element).visitChildren(mark);
}

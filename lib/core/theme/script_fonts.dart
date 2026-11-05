import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' as google_fonts;

import '../storage/onboarding_storage.dart';

/// The bundled font behind the app's Latin fonts for the reader's language, or
/// null to leave that language to the phone's own font.
///
/// Bengali is bundled because of what iOS does with it: its Kohinoor Bangla
/// draws 400 thin and 500, 600 and 700 all the same heavy bold, so a thin
/// summary sat under bold points and headlines with nothing between them.
///
/// Only while the app is in Bengali: the font also has the danda and the
/// joiners, which Hindi and Odia text would otherwise pick up from it.
List<String>? get scriptFontFallback =>
    OnboardingStorage.languageCode == 'bn' ? const ['NotoSansBengali'] : null;

extension on TextStyle {
  TextStyle get _withScriptFont {
    final script = scriptFontFallback;
    if (script == null) return this;
    return copyWith(fontFamilyFallback: [...script, ...?fontFamilyFallback]);
  }
}

/// The google_fonts calls the app makes, with [scriptFontFallback] added. Import
/// this rather than the package: its styles each name their own fallback, which
/// overrides one set on the theme, so it has to be added to each style.
abstract final class GoogleFonts {
  static TextStyle inter({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
    Color? decorationColor,
  }) => google_fonts.GoogleFonts.inter(
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
    decorationColor: decorationColor,
  )._withScriptFont;

  static TextStyle lora({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
    Color? decorationColor,
  }) => google_fonts.GoogleFonts.lora(
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
    decorationColor: decorationColor,
  )._withScriptFont;

  static TextStyle publicSans({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
    Color? decorationColor,
  }) => google_fonts.GoogleFonts.publicSans(
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
    decorationColor: decorationColor,
  )._withScriptFont;

  static TextStyle robotoMono({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
    Color? decorationColor,
  }) => google_fonts.GoogleFonts.robotoMono(
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
    decorationColor: decorationColor,
  )._withScriptFont;

  /// Inter for the theme's text, which is what plain [Text] widgets inherit.
  static TextTheme interTextTheme(TextTheme base) {
    final theme = google_fonts.GoogleFonts.interTextTheme(base);
    final script = scriptFontFallback;
    return script == null
        ? theme
        : theme.apply(fontFamilyFallback: [...script, 'Inter']);
  }
}

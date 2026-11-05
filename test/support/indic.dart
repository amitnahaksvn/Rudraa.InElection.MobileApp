// What a Hindi, Telugu or Odia screen is really drawn in on Android, so a
// layout is measured as it will be on the phone and not in the test font.
//
// The fonts are Android's own (Noto Sans Devanagari, Telugu and Oriya), the
// ones that draw those scripts when Inter has no glyph for them. They set a
// line 24 to 25pt tall at the reading size where Inter sets 22, which is what
// the summary and its points have to be measured with.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:shared_preferences/shared_preferences.dart';

const indicLanguages = {
  'hi': 'Hindi',
  'te': 'Telugu',
  'or': 'Odia',
  'bn': 'Bengali',
};

const _fallback = [
  'NotoSansDevanagari',
  'NotoSansTelugu',
  'NotoSansOriya',
  'NotoSansBengali',
];

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final file in files) {
    final bytes = File('test/fonts/$file').readAsBytesSync();
    loader.addFont(
      Future.value(ByteData.sublistView(Uint8List.fromList(bytes))),
    );
  }
  await loader.load();
}

/// Loads the app's own fonts and the Indic fallbacks. Call inside `runAsync`.
Future<void> loadFonts() async {
  for (final w in [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
    FontWeight.w800,
  ]) {
    GoogleFonts.publicSans(fontWeight: w);
    GoogleFonts.inter(fontWeight: w);
    if (w != FontWeight.w500 && w != FontWeight.w800) {
      GoogleFonts.lora(fontWeight: w);
    }
  }
  await GoogleFonts.pendingFonts();
  await _load('NotoSansDevanagari', ['NotoSansDevanagari-VF.ttf']);
  await _load('NotoSansTelugu', ['NotoSansTelugu-VF.ttf']);
  // The app's own, not Android's: Bengali is bundled (see script_fonts.dart).
  final bengali = FontLoader('NotoSansBengali');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File(
      'assets/fonts/NotoSansBengali-$weight.ttf',
    ).readAsBytesSync();
    bengali.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await bengali.load();
  await _load('NotoSansOriya', [
    'NotoSansOriya-Regular.ttf',
    'NotoSansOriya-Bold.ttf',
  ]);
}

/// [theme] with the Indic fonts as the fallback for every text style, as the
/// phone falls back to them; what an explicit style does not name it inherits.
ThemeData withIndicFallback(ThemeData theme) => theme.copyWith(
  textTheme: theme.textTheme.apply(fontFamilyFallback: _fallback),
  primaryTextTheme: theme.primaryTextTheme.apply(fontFamilyFallback: _fallback),
);

/// The app set to [code] ('en', 'hi', 'te', 'or' or 'bn').
Future<void> useLanguage(String code) async {
  SharedPreferences.setMockInitialValues({});
  // Bengali is offered by the API rather than shipped in kAppLanguages.
  OnboardingStorage.setLanguages([
    ...kAppLanguages,
    const AppLanguage(code: 'bn', nativeName: 'বাংলা', englishName: 'Bengali'),
  ]);
  await OnboardingStorage.init();
  await OnboardingStorage.setLanguage(code);
}

/// The stories the feed returned in [code] on 24 Oct 2026: whole translations,
/// the longest of them past 650 letters, some with points.
List<NewsArticle> feedIn(String code) {
  final json = jsonDecode(
    File('test/fixtures/feed_$code.json').readAsStringSync(),
  );
  return [
    for (final item in json as List)
      NewsArticle.fromJson(item as Map<String, dynamic>),
  ];
}

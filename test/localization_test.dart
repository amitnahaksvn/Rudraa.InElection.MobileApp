import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/localization/app_strings.dart';
import 'package:in_election/core/localization/locale_cubit.dart';
import 'package:in_election/core/localization/news_language.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';

/// Every English label the code passes to tr()/trf(), read from the source.
Set<String> _labelsInCode() {
  final pattern = RegExp(
    r"""\btrf?\(\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")""",
  );
  final labels = <String>{};
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    if (file.path.contains('core/localization')) continue;
    for (final m in pattern.allMatches(file.readAsStringSync())) {
      // Source text, so turn the escapes the tables were compiled from back
      // into characters.
      labels.add(
        (m.group(1) ?? m.group(2)!)
            .replaceAll(r'\n', '\n')
            .replaceAll(r"\'", "'")
            .replaceAll(r'\$', r'$'),
      );
    }
  }
  return labels;
}

Set<String> _placeholders(String s) =>
    RegExp(r'\{\w+\}').allMatches(s).map((m) => m.group(0)!).toSet();

/// Reads [label] the way a widget does, so the test sees what a reader sees.
class _Label extends StatelessWidget {
  final String label;
  const _Label(this.label);
  @override
  Widget build(BuildContext context) => Text(tr(label));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await OnboardingStorage.init();
  });

  test('Every label in the app is translated into Hindi, Telugu and Odia', () {
    final labels = _labelsInCode();
    expect(labels.length, greaterThan(400));
    for (final code in ['hi', 'te', 'or']) {
      final table = kTranslations[code]!;
      final missing = labels.where((l) => !table.containsKey(l)).toList();
      expect(missing, isEmpty, reason: '$code is missing $missing');
    }
  });

  test('A translation keeps every placeholder its English has', () {
    for (final code in ['hi', 'te', 'or']) {
      kTranslations[code]!.forEach((english, translated) {
        // An ordinal ({nth}: "18th") is written as the plain number ({n})
        // in a language with its own ordinal suffix.
        final want = _placeholders(english)..remove('{nth}');
        final got = _placeholders(translated)..remove('{n}');
        expect(
          got.difference({...want, '{n}'}),
          isEmpty,
          reason: '$code "$english" -> "$translated"',
        );
        expect(
          want.difference(_placeholders(translated))..remove('{n}'),
          isEmpty,
          reason: '$code "$english" -> "$translated"',
        );
      });
    }
  });

  test(
    'English asks the API for nothing; another language adds lang=',
    () async {
      expect(
        withNewsLanguage('/api/NewsFeed?limit=25'),
        '/api/NewsFeed?limit=25',
      );
      await OnboardingStorage.setLanguage('te');
      expect(
        withNewsLanguage('/api/NewsFeed?limit=25'),
        '/api/NewsFeed?limit=25&lang=te',
      );
      expect(
        withNewsLanguage('/api/NewsFeed/articles/x'),
        '/api/NewsFeed/articles/x?lang=te',
      );
    },
  );

  test(
    'Only the translated languages can be chosen; anything else is English',
    () async {
      expect(kAppLanguages.map((l) => l.code), [
        'en',
        'hi',
        'te',
        'or',
        'kn',
        'ta',
        'bn',
      ]);
      await OnboardingStorage.setLanguage('mr');
      expect(OnboardingStorage.languageCode, 'en');
      await OnboardingStorage.setLanguage('or');
      expect(OnboardingStorage.languageCode, 'or');
    },
  );

  test('A missing translation falls back to English, then to the key', () {
    const odia = AppLocalizations(Locale('or'));
    expect(odia.t('Why it matters'), isNot('Why it matters'));
    expect(odia.t('A label nobody translated'), 'A label nobody translated');
    expect(odia.f('{n} sources', {'n': '4'}), contains('4'));
  });

  testWidgets('Choosing a language relabels a screen that is already open', (
    tester,
  ) async {
    final cubit = LocaleCubit();
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: BlocConsumer<LocaleCubit, Locale>(
          listener: (context, _) => WidgetsBinding.instance
              .addPostFrameCallback((_) => relabelAll(context)),
          builder: (context, locale) => MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // const: nothing about it changes, so only relabelAll rebuilds it.
            home: const Scaffold(body: _Label('Why it matters')),
          ),
        ),
      ),
    );
    expect(find.text('Why it matters'), findsOneWidget);

    await cubit.setLanguage('hi');
    await tester.pump();
    await tester.pump();
    expect(find.text('यह क्यों मायने रखता है'), findsOneWidget);

    await cubit.setLanguage('or');
    await tester.pump();
    await tester.pump();
    expect(find.text('ଏହା କାହିଁକି ଗୁରୁତ୍ୱପୂର୍ଣ୍ଣ'), findsOneWidget);

    await cubit.setLanguage('en');
    await tester.pump();
    await tester.pump();
    expect(find.text('Why it matters'), findsOneWidget);
  });
}

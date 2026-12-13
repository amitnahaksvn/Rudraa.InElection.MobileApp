// The names that come with the data (Prime Ministers and their parties, states,
// the words of an election's name) are in the reader's language on every
// screen; dates and party abbreviations stay as they are.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/utils/inr_format.dart';
import 'package:in_election/core/localization/names.dart';
import 'package:in_election/features/map/data/prime_ministers.dart';

final _indic = RegExp('[ऀ-ॿఀ-౿଀-୿]');

void main() {
  test(
    'A name is in Hindi, Telugu or Odia, and in English where English is chosen',
    () {
      expect(localName('Morarji Desai', languageCode: 'hi'), 'मोरारजी देसाई');
      expect(localName('Morarji Desai', languageCode: 'te'), 'మొరార్జీ దేశాయ్');
      expect(localName('Morarji Desai', languageCode: 'or'), 'ମୋରାରଜୀ ଦେଶାଇ');
      expect(localName('Morarji Desai', languageCode: 'en'), 'Morarji Desai');
    },
  );

  test('A name with no entry is shown as it was given, never blank', () {
    expect(localName('A. N. Other', languageCode: 'hi'), 'A. N. Other');
    expect(localName('', languageCode: 'te'), '');
  });

  test('A state is found by its other spellings too', () {
    expect(localName('Orissa', languageCode: 'hi'), 'ओडिशा');
    expect(localName('NCT of Delhi', languageCode: 'te'), 'ఢిల్లీ');
    expect(localName('Jammu & Kashmir', languageCode: 'or'), 'ଜମ୍ମୁ ଓ କଶ୍ମୀର');
    expect(localName('  odisha ', languageCode: 'hi'), 'ओडिशा');
  });

  test(
    'An election\'s name has its words and its state translated, and keeps its year',
    () {
      expect(
        localElectionName('Lok Sabha Election 1977', languageCode: 'hi'),
        'लोकसभा चुनाव 1977',
      );
      expect(
        localElectionName('Lok Sabha Election 1977', languageCode: 'te'),
        'లోక్‌సభ ఎన్నికలు 1977',
      );
      expect(
        localElectionName('Lok Sabha Election 1977', languageCode: 'or'),
        'ଲୋକସଭା ନିର୍ବାଚନ 1977',
      );
      expect(
        localElectionName(
          'Assam Legislative Assembly Election 2026',
          languageCode: 'hi',
        ),
        'असम विधानसभा चुनाव 2026',
      );
      expect(
        localElectionName('General election 2024', languageCode: 'hi'),
        'आम चुनाव 2024',
      );
      expect(
        localElectionName('Lok Sabha Election 1977', languageCode: 'en'),
        'Lok Sabha Election 1977',
      );
    },
  );

  test(
    'Every Prime Minister and party in the bundled data has a name in all three languages',
    () {
      final missing = <String>[];
      for (final t in primeMinisterTerms) {
        for (final english in {t.name, t.party}) {
          for (final code in ['hi', 'te', 'or']) {
            if (!localName(english, languageCode: code).contains(_indic)) {
              missing.add('$code: $english');
            }
          }
        }
      }
      expect(missing, isEmpty);
    },
  );

  test('Every state and Union Territory has a name in all three languages', () {
    const states = [
      'Andhra Pradesh',
      'Arunachal Pradesh',
      'Assam',
      'Bihar',
      'Chhattisgarh',
      'Goa',
      'Gujarat',
      'Haryana',
      'Himachal Pradesh',
      'Jharkhand',
      'Karnataka',
      'Kerala',
      'Madhya Pradesh',
      'Maharashtra',
      'Manipur',
      'Meghalaya',
      'Mizoram',
      'Nagaland',
      'Odisha',
      'Punjab',
      'Rajasthan',
      'Sikkim',
      'Tamil Nadu',
      'Telangana',
      'Tripura',
      'Uttar Pradesh',
      'Uttarakhand',
      'West Bengal',
      'Andaman and Nicobar Islands',
      'Chandigarh',
      'Dadra and Nagar Haveli and Daman and Diu',
      'Delhi',
      'Jammu and Kashmir',
      'Ladakh',
      'Lakshadweep',
      'Puducherry',
    ];
    for (final state in states) {
      for (final code in ['hi', 'te', 'or']) {
        expect(
          localName(state, languageCode: code),
          contains(_indic),
          reason: '$code: $state',
        );
      }
    }
  });

  test('The main parties are named in all three languages', () {
    const parties = [
      'Bharatiya Janata Party',
      'Indian National Congress',
      'Aam Aadmi Party',
      'Samajwadi Party',
      'All India Trinamool Congress',
      'Nationalist Congress Party',
      'Shiv Sena',
      'Telugu Desam Party',
      'Dravida Munnetra Kazhagam',
      'Biju Janata Dal',
      'Independent',
    ];
    for (final party in parties) {
      for (final code in ['hi', 'te', 'or']) {
        expect(
          localName(party, languageCode: code),
          contains(_indic),
          reason: '$code: $party',
        );
      }
    }
  });

  group('the kind of election', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await OnboardingStorage.init();
      await OnboardingStorage.setLanguage('hi');
      AppLocalizations.current = const AppLocalizations(Locale('hi'));
    });

    tearDown(
      () => AppLocalizations.current = const AppLocalizations(Locale('en')),
    );

    test('is named in the reader\'s language', () {
      expect(localElectionType('LokSabha'), 'लोकसभा');
      expect(localElectionType('Assembly'), 'विधानसभा');
      expect(localElectionType('ByElection'), contains(_indic));
      expect(localElectionType('Something else'), 'Something else');
    });

    test('and an amount is in crores and lakhs written in it', () {
      expect(inrCompact(754900000), '₹75.49 करोड़');
      expect(inrCompact(5630000), '₹56.3 लाख');
      expect(inrCompact(8500), '₹8,500');
    });
  });
}

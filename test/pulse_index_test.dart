import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/features/pulse/data/pulse_index.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Event names follow a change of language', () async {
    SharedPreferences.setMockInitialValues({});
    await OnboardingStorage.init();
    final asked = <String?>[];
    final client = MockClient((request) async {
      if (!request.url.path.endsWith('/pulse')) {
        return http.Response('{}', 200);
      }
      final lang = request.url.queryParameters['lang'];
      asked.add(lang);
      final name = lang == 'hi' ? 'व्यापार समझौता' : 'Trade Deal';
      return http.Response.bytes(
        utf8.encode(
          jsonEncode([
            // No picture: nothing for the prefetch to download here.
            {'incidentId': 'inc1', 'name': name, 'imageUrl': ''},
          ]),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await http.runWithClient(() async {
      Future<void> load() async {
        PulseIndex.instance.ensureLoaded();
        await pumpEventQueue();
      }

      await load();
      expect(PulseIndex.instance.forIncident('inc1')?.name, 'Trade Deal');

      await OnboardingStorage.setLanguage('hi');
      await load();
      await load();
      expect(PulseIndex.instance.forIncident('inc1')?.name, 'व्यापार समझौता');
      expect(asked, [null, 'hi']);
    }, () => client);
  });
}

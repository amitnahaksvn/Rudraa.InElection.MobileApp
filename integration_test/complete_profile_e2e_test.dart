// Sign-in on a device, ending in the new "Complete your profile" step, with
// the API answered in-process (no SMS, no real account):
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/complete_profile_e2e_test.dart -d <device>
//
// Screenshots land in build/screenshots/profile_<step>.png.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/pages/phone_page.dart';
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';

String _jwt() {
  final claims = {
    'sub': 'e2e-new-reader',
    'unique_name': '+919876543210',
    'exp':
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000,
  };
  return 'header.${base64Url.encode(utf8.encode(jsonEncode(claims)))}.signature';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder f, [int tenths = 10]) async {
    await tester.ensureVisible(f.first);
    await wait(tester, 3);
    await tester.tap(f.first);
    await wait(tester, tenths);
  }

  Future<void> shot(String name) async {
    await binding.convertFlutterSurfaceToImage().catchError((_) {});
    await binding.takeScreenshot('profile_$name');
  }

  /// The real sign-in pages, from a host page's "Sign in" button. Returns the
  /// profile saves the API received and what sign-in closed with.
  Future<(List<Map<String, dynamic>>, List<bool?>)> start(
    WidgetTester tester, {
    required bool dark,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await (await SharedPreferences.getInstance()).clear();
    await TokenStorage.init();
    final saves = <Map<String, dynamic>>[];
    Map<String, dynamic> profile = {'phoneNumber': '+919876543210'};
    final api = ApiClient(
      transport: MockClient((request) async {
        switch (request.url.path) {
          case '/auth/otp/request':
            return http.Response('{}', 200);
          case '/auth/otp/verify':
            return http.Response(jsonEncode({'token': _jwt()}), 200);
          case '/api/Users/me':
            if (request.method == 'POST') {
              profile = jsonDecode(request.body) as Map<String, dynamic>;
              saves.add(profile);
            }
            return http.Response(jsonEncode(profile), 200);
        }
        return http.Response('[]', 200);
      }),
    );
    final auth = AuthBloc(AuthRepository(api));
    final profiles = ProfileCubit(ProfileRepository(api));
    addTearDown(auth.close);
    addTearDown(profiles.close);
    final results = <bool?>[];
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider.value(value: profiles),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async => results.add(
                    await Navigator.of(context).push<bool>(
                      MaterialPageRoute(builder: (_) => const PhonePage()),
                    ),
                  ),
                  child: Text(
                    results.isEmpty ? 'Sign in' : 'Signed in: ${results.last}',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await wait(tester, 5);
    await tap(tester, find.text('Sign in'));
    await tester.enterText(find.byType(TextField), '9876543210');
    await wait(tester, 5);
    await tap(tester, find.text('Send OTP'));
    await tap(tester, find.text('OK'), 15);
    await tester.enterText(find.byType(TextField), '123456');
    await wait(tester, 30);
    return (saves, results);
  }

  testWidgets('new reader fills in the profile step and saves', (
    tester,
  ) async {
    final (saves, results) = await start(tester, dark: false);
    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    await shot('1_step_light');

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Asha');
    await tester.enterText(fields.at(1), 'Rao');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(tester, 5);
    await tap(tester, find.text('Female'));
    await tap(tester, find.text('Select date of birth'));
    await shot('2_dob_picker');
    await tap(tester, find.text('OK'));
    await shot('3_filled');

    await tap(tester, find.text('Save').last, 20);
    await shot('4_signed_in');
    expect(results, [true]);
    expect(saves.single['firstName'], 'Asha');
    expect(saves.single['gender'], 'female');
    expect(saves.single['dateOfBirth'], isNotNull);
    expect(TokenStorage.isAuthenticated, isTrue);
  });

  testWidgets('new reader skips the profile step (dark)', (tester) async {
    final (saves, results) = await start(tester, dark: true);
    expect(find.text('Complete your profile'), findsOneWidget);
    await shot('5_step_dark');
    await tap(tester, find.text('Skip'), 15);
    await shot('6_skipped');
    expect(results, [true]);
    expect(saves, isEmpty);
    expect(TokenStorage.isAuthenticated, isTrue);
  });
}

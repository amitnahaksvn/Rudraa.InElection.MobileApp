import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/pages/otp_page.dart';
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/domain/entities/user_profile.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  final claims = {
    'sub': 'new-reader',
    'unique_name': '+919876543210',
    'exp':
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000,
  };
  return 'header.${base64Url.encode(utf8.encode(jsonEncode(claims)))}.signature';
}

class _Profiles extends ProfileRepository {
  _Profiles(this.profile) : super(const ApiClient());
  UserProfile profile;
  final saved = <UserProfile>[];
  @override
  Future<UserProfile> loadProfile() async => profile;
  @override
  Future<UserProfile> saveProfile(UserProfile p) async {
    saved.add(p);
    return profile = p;
  }
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
  });

  /// The OTP page's resend countdown ticks every second, so pumpAndSettle
  /// would never return while it is open.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opens the OTP page from a host page, enters a code the API accepts, and
  /// returns what the sign-in route closed with (null while still open).
  Future<List<bool?>> signIn(WidgetTester tester, _Profiles repo) async {
    final auth = AuthBloc(
      AuthRepository(
        ApiClient(
          transport: MockClient(
            (_) async => http.Response(jsonEncode({'token': _jwt()}), 200),
          ),
        ),
      ),
    );
    final profiles = ProfileCubit(repo);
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
          theme: AppTheme.light(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => results.add(
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) =>
                          const OtpPage(phoneNumber: '+919876543210'),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '123456');
    await settle(tester);
    return results;
  }

  testWidgets('a new reader is asked for name, gender and DOB, and may skip', (
    tester,
  ) async {
    final repo = _Profiles(UserProfile.empty);
    final results = await signIn(tester, repo);

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('FIRST NAME *'), findsOneWidget);
    expect(find.text('LAST NAME *'), findsOneWidget);
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('DATE OF BIRTH *'), findsOneWidget);
    expect(find.text('POLITICAL PARTY AFFILIATION'), findsNothing);
    expect(results, isEmpty, reason: 'sign-in waits for the profile step');

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(results, [true]);
    expect(repo.saved, isEmpty);
    expect(TokenStorage.isAuthenticated, isTrue);
  });

  testWidgets('saving the details finishes sign-in', (tester) async {
    final repo = _Profiles(UserProfile.empty);
    final results = await signIn(tester, repo);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Asha');
    await tester.enterText(fields.at(1), 'Rao');
    await tester.tap(find.text('Female'));
    await tester.tap(find.text('Select date of birth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();

    expect(results, [true]);
    expect(repo.saved.single.firstName, 'Asha');
    expect(repo.saved.single.lastName, 'Rao');
    expect(repo.saved.single.gender, 'female');
    expect(repo.saved.single.dateOfBirth, isNotNull);
  });

  testWidgets('a reader whose profile is complete goes straight in', (
    tester,
  ) async {
    final repo = _Profiles(
      UserProfile(
        firstName: 'Amit',
        lastName: 'Example',
        dateOfBirth: DateTime(1990),
      ),
    );
    final results = await signIn(tester, repo);
    expect(find.text('Complete your profile'), findsNothing);
    expect(results, [true]);
  });
}

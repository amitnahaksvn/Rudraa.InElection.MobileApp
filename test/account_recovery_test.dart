import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/localization/locale_cubit.dart';
import 'package:in_election/features/settings/presentation/pages/you_page.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_event.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_state.dart';
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/domain/entities/user_profile.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:in_election/features/profile/presentation/pages/profile_edit_page.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/core/branding/app_brand.dart';

String token(String id, {bool expired = false}) {
  final claims = {
    'sub': id,
    'unique_name': '+911234567890',
    'exp':
        DateTime.now()
            .add(Duration(hours: expired ? -1 : 1))
            .millisecondsSinceEpoch ~/
        1000,
  };
  return 'header.${base64Url.encode(utf8.encode(jsonEncode(claims)))}.signature';
}

class ProfileFixture extends ProfileRepository {
  ProfileFixture(this.profile) : super(const ApiClient());
  final UserProfile profile;
  bool failSave = false;
  int saves = 0;
  @override
  Future<UserProfile> loadProfile() async => profile;
  @override
  Future<UserProfile> saveProfile(UserProfile profile) async {
    saves++;
    if (failSave) throw const ApiException(500, 'Failed');
    return profile;
  }
}

class EmptyFeed extends NewsRepository {
  @override
  Future<NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async => const NewsFeedPage(items: [], nextCursor: null);
}

class EmptyInteractions extends NewsInteractionRepository {
  EmptyInteractions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => const InteractionState();
}

Widget editor(ProfileCubit cubit) => BlocProvider.value(
  value: cubit,
  child: MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: const ProfileEditPage(),
  ),
);

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
  });

  test(
    'OTP success reloads profile, retains phone, and logout clears account data',
    () async {
      final jwt = token('account');
      var profileCalls = 0;
      final api = ApiClient(
        transport: MockClient((request) async {
          if (request.url.path == '/auth/otp/verify') {
            return http.Response(jsonEncode({'token': jwt}), 200);
          }
          expect(request.headers['Authorization'], 'Bearer $jwt');
          if (request.url.path == '/api/NewsInteractions/saved') {
            if (request.method == 'POST') {
              return http.Response('true', 200);
            }
            return http.Response(
              '[{"articleId":"saved","title":"Saved story"}]',
              200,
            );
          }
          profileCalls++;
          return http.Response(
            jsonEncode({
              'firstName': 'Amit',
              'lastName': 'Example',
              'dateOfBirth': '1990-01-01',
            }),
            200,
          );
        }),
      );
      final profile = ProfileCubit(ProfileRepository(api));
      final auth = AuthBloc(AuthRepository(api));
      addTearDown(profile.close);
      addTearDown(auth.close);
      final loaded = profile.stream.firstWhere((state) => state.loaded);
      final signedIn = auth.stream.firstWhere(
        (state) => state.status == AuthStatus.authenticated,
      );
      auth.add(const AuthOtpSubmitted('+911234567890', '123456'));
      await signedIn;
      await loaded;
      expect(profileCalls, 1);
      expect(profile.state.profile.firstName, 'Amit');
      expect(profile.state.profile.phoneNumber, '+911234567890');
      expect(auth.state.phoneNumber, '+911234567890');
      final articles = NewsInteractionRepository(api);
      await articles.setSaved(
        const NewsArticle(
          id: 'saved',
          title: 'Saved story',
          summary: '',
          source: '',
          url: '',
          category: 'General',
        ),
        true,
      );
      expect((await articles.getSaved()).single.title, 'Saved story');
      await TokenStorage.init();
      expect(TokenStorage.phoneNumber, '+911234567890');
      await TokenStorage.clear();
      expect(profile.state.profile.isEmpty, isTrue);
    },
  );

  testWidgets(
    'You reflects guest, signed-in and expired sessions without reopening',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final profile = ProfileCubit(
        ProfileFixture(
          const UserProfile(
            firstName: 'Amit',
            lastName: 'Example',
            phoneNumber: '+911234567890',
          ),
        ),
      );
      final reel = ReelBloc(EmptyFeed(), EmptyInteractions());
      final auth = AuthBloc(const AuthRepository(ApiClient()));
      final locale = LocaleCubit();
      addTearDown(profile.close);
      addTearDown(reel.close);
      addTearDown(auth.close);
      addTearDown(locale.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: profile),
            BlocProvider.value(value: reel),
            BlocProvider.value(value: auth),
            BlocProvider.value(value: locale),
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
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const YouPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Make $kAppName yours'), findsOneWidget);
      await TokenStorage.save(token('a'), phoneNumber: '+911234567890');
      await tester.pumpAndSettle();
      expect(find.text('Signed in'), findsOneWidget);
      expect(find.text('Amit Example'), findsOneWidget);
      expect(
        find.textContaining('Save articles, like stories'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await TokenStorage.clear(expired: true);
      await tester.pumpAndSettle();
      expect(find.text('Your session expired'), findsOneWidget);
      expect(find.text('Amit Example'), findsNothing);
    },
  );

  test(
    'Expired and preview tokens do not restore a signed-in session',
    () async {
      for (final old in [token('old', expired: true), 'dev-bypass-token']) {
        SharedPreferences.setMockInitialValues({'auth_token': old});
        await TokenStorage.init();
        expect(TokenStorage.isAuthenticated, isFalse);
        expect(TokenStorage.token, isNull);
      }
    },
  );

  test(
    'Failed profile reads and writes remain errors, never cached success',
    () async {
      await TokenStorage.save(token('a'));
      final repo = ProfileRepository(
        ApiClient(
          transport: MockClient((_) async => http.Response('unavailable', 503)),
        ),
      );
      await expectLater(repo.loadProfile(), throwsA(isA<ApiException>()));
      await expectLater(
        repo.saveProfile(const UserProfile(firstName: 'New')),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test(
    'A rejected session clears auth; a stale 401 cannot clear a newer login',
    () async {
      await TokenStorage.save(token('a'));
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final api = ApiClient(
        transport: MockClient((_) {
          started.complete();
          return response.future;
        }),
      );
      final request = api.get('/api/Users/me');
      final failed = expectLater(request, throwsA(isA<ApiException>()));
      await started.future;
      final newer = token('b');
      await TokenStorage.save(newer);
      response.complete(http.Response('', 401));
      await failed;
      expect(TokenStorage.token, newer);
      final rejected = ApiClient(
        transport: MockClient((_) async => http.Response('', 401)),
      );
      await expectLater(
        rejected.get('/api/Users/me'),
        throwsA(isA<ApiException>()),
      );
      expect(TokenStorage.isAuthenticated, isFalse);
      expect(TokenStorage.sessionExpired, isTrue);
    },
  );

  test(
    'An old account profile response cannot populate a new account',
    () async {
      await TokenStorage.save(token('a'));
      final old = Completer<http.Response>();
      var calls = 0;
      final cubit = ProfileCubit(
        ProfileRepository(
          ApiClient(
            transport: MockClient((_) async {
              if (++calls == 1) return old.future;
              return http.Response('{"firstName":"New account"}', 200);
            }),
          ),
        ),
      );
      addTearDown(cubit.close);
      final loading = cubit.load();
      final loaded = cubit.stream.firstWhere((state) => state.loaded);
      await TokenStorage.save(token('b'));
      await loaded;
      old.complete(http.Response('{"firstName":"Old account"}', 200));
      await loading;
      expect(cubit.state.profile.firstName, 'New account');
    },
  );

  test('An API false response does not mark a bookmark as saved', () async {
    final repo = NewsInteractionRepository(
      ApiClient(
        transport: MockClient((_) async => http.Response('false', 200)),
      ),
    );
    await expectLater(
      repo.setSaved(
        const NewsArticle(
          id: 'a',
          title: 'a',
          summary: '',
          source: '',
          url: '',
          category: 'General',
        ),
        true,
      ),
      throwsA(isA<ApiException>()),
    );
  });

  testWidgets(
    'Required fields block profile save and verified phone is read-only',
    (tester) async {
      await TokenStorage.save(token('a'), phoneNumber: '+911234567890');
      final repo = ProfileFixture(UserProfile.empty);
      final cubit = ProfileCubit(repo);
      addTearDown(cubit.close);
      await cubit.load();
      await tester.pumpWidget(editor(cubit));
      await tester.pumpAndSettle();
      final phone = tester.widget<TextField>(find.byType(TextField).at(2));
      expect(phone.controller!.text, '+911234567890');
      expect(phone.readOnly, isTrue);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppBar),
              matching: find.byType(TextButton),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(repo.saves, 0);
      expect(find.text('First name is required'), findsOneWidget);
      expect(find.text('Last name is required'), findsOneWidget);
      await tester.ensureVisible(find.text('Date of birth is required'));
      await tester.pumpAndSettle();
      expect(find.text('Date of birth is required'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Save failure keeps edits visible for retry', (tester) async {
    final repo = ProfileFixture(
      UserProfile(
        firstName: 'Amit',
        lastName: 'Example',
        dateOfBirth: DateTime(1990),
      ),
    )..failSave = true;
    final cubit = ProfileCubit(repo);
    addTearDown(cubit.close);
    await cubit.load();
    await tester.pumpWidget(editor(cubit));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Changed');
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppBar),
            matching: find.byType(TextButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(find.textContaining('Could not save your profile'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'Changed',
    );
    expect(cubit.state.profile.firstName, 'Amit');
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/domain/entities/user_profile.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/settings/presentation/pages/you_page.dart';

class _EmptyFeed extends NewsRepository {
  @override
  Future<model.NewsFeedPage> getFeed({
    String? before,
    int limit = 25,
    FeedTab tab = FeedTab.forYou,
    Iterable<String> following = const [],
  }) async => const model.NewsFeedPage(items: []);
}

class _NoInteractions extends NewsInteractionRepository {
  _NoInteractions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => const InteractionState();
}

class _Account extends ProfileRepository {
  final bool fails;
  int deletions = 0;
  _Account({this.fails = false}) : super(const ApiClient());
  @override
  Future<UserProfile> loadProfile() async => UserProfile.empty;
  @override
  Future<void> deleteAccount() async {
    deletions++;
    if (fails) throw const ApiException(500, '');
  }
}

Future<void> _pumpYou(WidgetTester tester, _Account account) async {
  final auth = AuthBloc(AuthRepository(const ApiClient()));
  final reel = ReelBloc(_EmptyFeed(), _NoInteractions());
  final profile = ProfileCubit(account);
  addTearDown(auth.close);
  addTearDown(reel.close);
  addTearDown(profile.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: auth),
        BlocProvider.value(value: reel),
        BlocProvider.value(value: profile),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const YouPage(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Brings the delete button fully into view: scrolled only until it shows,
/// it can sit under the bottom edge, where a tap does not land.
Future<void> _scrollToDelete(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byKey(YouPage.deleteAccountKey),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.byKey(YouPage.deleteAccountKey));
  await tester.pumpAndSettle();
}

Future<void> _confirmDeletion(WidgetTester tester) async {
  await _scrollToDelete(tester);
  await tester.tap(find.byKey(YouPage.deleteAccountKey));
  await tester.pumpAndSettle();
  expect(find.text('Delete your account?'), findsOneWidget);
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Delete account'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await ThemeStorage.init();
    await TokenStorage.save('token', phoneNumber: '+911234567890');
  });

  testWidgets('Deleting the account asks first, then signs out', (
    tester,
  ) async {
    final account = _Account();
    await _pumpYou(tester, account);
    await _confirmDeletion(tester);
    expect(account.deletions, 1);
    expect(TokenStorage.isAuthenticated, isFalse);
    expect(find.text('Your account has been deleted.'), findsOneWidget);
    expect(find.byKey(YouPage.deleteAccountKey), findsNothing);
  });

  testWidgets('Cancelling deletes nothing', (tester) async {
    final account = _Account();
    await _pumpYou(tester, account);
    await _scrollToDelete(tester);
    await tester.tap(find.byKey(YouPage.deleteAccountKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(account.deletions, 0);
    expect(TokenStorage.isAuthenticated, isTrue);
  });

  testWidgets('A failed deletion keeps the reader signed in', (tester) async {
    final account = _Account(fails: true);
    await _pumpYou(tester, account);
    await _confirmDeletion(tester);
    expect(account.deletions, 1);
    expect(TokenStorage.isAuthenticated, isTrue);
    expect(
      find.text('Could not delete your account. Please try again.'),
      findsOneWidget,
    );
  });
}

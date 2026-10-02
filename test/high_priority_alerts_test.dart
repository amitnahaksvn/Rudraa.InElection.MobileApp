import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/article_link.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart'
    as model;
import 'package:in_election/features/profile/data/profile_repository.dart';
import 'package:in_election/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/settings/presentation/pages/you_page.dart';

class _EmptyFeed extends NewsRepository {
  @override
  Future<model.NewsFeedPage> getFeed({String? before, int limit = 25}) async =>
      const model.NewsFeedPage(items: []);
}

class _NoInteractions extends NewsInteractionRepository {
  _NoInteractions() : super(const ApiClient());
  @override
  Future<InteractionState> getState() async => const InteractionState();
}

const _switch = ValueKey('highPriorityAlertsSwitch');

Future<void> _pumpYou(WidgetTester tester) async {
  final auth = AuthBloc(AuthRepository(const ApiClient()));
  final reel = ReelBloc(_EmptyFeed(), _NoInteractions());
  final profile = ProfileCubit(ProfileRepository(const ApiClient()));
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
      child: MaterialApp(theme: AppTheme.light(), home: const YouPage()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(_switch));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await ThemeStorage.init();
    PushNotifications.status.value = PushStatus.unavailable;
  });

  testWidgets('a build without Firebase shows the switch, disabled', (
    tester,
  ) async {
    await _pumpYou(tester);
    expect(find.text('High-priority alerts'), findsOneWidget);
    expect(find.text('Not available in this version'), findsOneWidget);
    final toggle = tester.widget<Switch>(find.byKey(_switch));
    expect(toggle.value, isFalse);
    expect(toggle.onChanged, isNull);
  });

  testWidgets('the switch follows the alerts status', (tester) async {
    PushNotifications.status.value = PushStatus.off;
    await _pumpYou(tester);
    expect(find.text('Only breaking, high-impact stories'), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(_switch)).value, isFalse);

    PushNotifications.status.value = PushStatus.on;
    await tester.pump();
    expect(tester.widget<Switch>(find.byKey(_switch)).value, isTrue);
  });

  testWidgets('alerts blocked by the system explain where to fix it', (
    tester,
  ) async {
    PushNotifications.status.value = PushStatus.blocked;
    await _pumpYou(tester);
    expect(find.text('Blocked in device settings'), findsOneWidget);
    await tester.tap(find.byKey(_switch));
    await tester.pumpAndSettle();
    expect(find.text('Notifications are off'), findsOneWidget);
  });

  test('alerts are off until the reader turns them on', () async {
    expect(await NotificationStorage.enabled(), isFalse);
    expect(await NotificationStorage.joined(), isFalse);
  });

  test('an alert link opens through the same strict article check', () {
    const id = '66f1c2a9b4e3d2a1c0f9e8d7';
    final link = PushNotifications.linkOf('civix://article/$id');
    expect(link, isNotNull);
    expect(ArticleLink.articleIdOf(link!), id);

    expect(PushNotifications.linkOf(null), isNull);
    expect(PushNotifications.linkOf(''), isNull);
    final other = PushNotifications.linkOf('civix://settings/$id');
    expect(ArticleLink.articleIdOf(other!), isNull);
  });
}

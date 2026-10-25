import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/core/branding/app_version.dart';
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
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/domain/summary_link.dart';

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

const _switch = ValueKey('highPriorityAlertsSwitch');
const _summarySwitch = ValueKey('summariesAlertsSwitch');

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
  // Below the reading lists; built only once scrolled to.
  await tester.scrollUntilVisible(
    find.byKey(_summarySwitch),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.byKey(_switch));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await ThemeStorage.init();
    for (final topic in AlertTopic.values) {
      PushNotifications.statusOf(topic).value = PushStatus.unavailable;
    }
  });

  testWidgets('a build without Firebase shows the switch, disabled', (
    tester,
  ) async {
    await _pumpYou(tester);
    expect(find.text('High-priority alerts'), findsOneWidget);
    // Both switches: breaking news and the summaries.
    expect(find.text('Not available right now'), findsNWidgets(2));
    final toggle = tester.widget<Switch>(find.byKey(_switch));
    expect(toggle.value, isFalse);
    expect(toggle.onChanged, isNull);
  });

  testWidgets('the switch follows the alerts status', (tester) async {
    PushNotifications.statusOf(AlertTopic.highPriority).value = PushStatus.off;
    await _pumpYou(tester);
    expect(find.text('Only critical breaking news'), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(_switch)).value, isFalse);

    PushNotifications.statusOf(AlertTopic.highPriority).value = PushStatus.on;
    await tester.pump();
    expect(tester.widget<Switch>(find.byKey(_switch)).value, isTrue);
  });

  testWidgets('alerts blocked by the system explain where to fix it', (
    tester,
  ) async {
    PushNotifications.statusOf(AlertTopic.highPriority).value =
        PushStatus.blocked;
    await _pumpYou(tester);
    expect(find.text('Blocked in device settings'), findsOneWidget);
    await tester.tap(find.byKey(_switch));
    await tester.pumpAndSettle();
    expect(find.text('Notifications are off'), findsOneWidget);
  });

  test('alerts are off until the reader turns them on', () async {
    for (final topic in AlertTopic.values) {
      expect(await NotificationStorage.enabled(topic), isFalse);
      expect(await NotificationStorage.joined(topic), isFalse);
    }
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

  testWidgets('summaries have their own switch, independent of breaking news', (
    tester,
  ) async {
    PushNotifications.statusOf(AlertTopic.highPriority).value = PushStatus.on;
    PushNotifications.statusOf(AlertTopic.summaries).value = PushStatus.off;
    await _pumpYou(tester);
    await tester.ensureVisible(find.byKey(_summarySwitch));
    expect(find.text('Daily & weekly summary'), findsOneWidget);
    expect(find.text('Every evening, and the week on Sundays'), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(_switch)).value, isTrue);
    expect(tester.widget<Switch>(find.byKey(_summarySwitch)).value, isFalse);
  });

  test('a summary alert opens the day or the week, and nothing else', () {
    expect(
      SummaryLink.kindOf(PushNotifications.linkOf('civix://summary/day')!),
      SummaryKind.day,
    );
    expect(
      SummaryLink.kindOf(PushNotifications.linkOf('civix://summary/week')!),
      SummaryKind.week,
    );
    for (final other in [
      'civix://summary/month',
      'civix://summary/day/extra',
      'civix://summary',
      'civix://summary/day?x=1',
      'https://example.com/summary/day',
      'civix://article/day',
    ]) {
      expect(SummaryLink.kindOf(Uri.parse(other)), isNull, reason: other);
    }
  });

  testWidgets('the You page shows the installed version', (tester) async {
    AppVersion.debugSet('1.0.11', '28');
    addTearDown(() => AppVersion.debugSet('', ''));
    await _pumpYou(tester);
    await tester.scrollUntilVisible(find.byKey(YouPage.versionKey), 200);
    expect(find.text('Version 1.0.11 (28)'), findsOneWidget);
  });

  testWidgets('no version line when the platform cannot say', (tester) async {
    AppVersion.debugSet('', '');
    await _pumpYou(tester);
    expect(find.byKey(YouPage.versionKey), findsNothing);
  });
}

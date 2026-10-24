import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/notifications/alerts_prompt.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';

Future<void> _openSheet(
  WidgetTester tester,
  Future<PushToggleResult> Function() enable,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => AlertsPromptSheet.show(context, enable: enable),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('accepting turns alerts on and confirms it', (tester) async {
    var calls = 0;
    await _openSheet(tester, () async {
      calls++;
      return PushToggleResult.done;
    });
    expect(find.text('Breaking election news'), findsOneWidget);
    expect(find.text('Daily and weekly summary'), findsOneWidget);

    await tester.tap(find.byKey(AlertsPromptSheet.enableKey));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('Stay ahead of the news'), findsNothing);
    expect(
      find.text('Alerts are on. Change them anytime in Settings.'),
      findsOneWidget,
    );
  });

  testWidgets('"Not now" closes without asking for permission', (tester) async {
    var calls = 0;
    await _openSheet(tester, () async {
      calls++;
      return PushToggleResult.done;
    });
    await tester.tap(find.byKey(AlertsPromptSheet.notNowKey));
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(find.text('Stay ahead of the news'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a refused system prompt says where to fix it', (tester) async {
    await _openSheet(tester, () async => PushToggleResult.permissionDenied);
    await tester.tap(find.byKey(AlertsPromptSheet.enableKey));
    await tester.pumpAndSettle();

    expect(find.textContaining('device settings'), findsOneWidget);
  });

  testWidgets('without Firebase the prompt is never offered', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'preferences_offered': true,
    });
    await OnboardingStorage.init();
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: AlertsPromptHost(
          navigatorKey: navigatorKey,
          delay: Duration.zero,
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(PushNotifications.isReady, isFalse);
    expect(find.byType(AlertsPromptSheet), findsNothing);
    expect(await NotificationStorage.offered(), isFalse);
    expect(await PushNotifications.shouldOffer(), isFalse);
  });

  test('the prompt is remembered once shown', () async {
    expect(await NotificationStorage.offered(), isFalse);
    await NotificationStorage.markOffered();
    expect(await NotificationStorage.offered(), isTrue);
  });
}

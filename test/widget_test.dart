import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/app.dart';
import 'package:in_election/core/storage/theme_storage.dart';
import 'package:in_election/core/storage/onboarding_storage.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/onboarding/presentation/pages/welcome_page.dart';
import 'package:in_election/features/auth/presentation/pages/phone_page.dart';
import 'package:in_election/features/news/presentation/pages/news_feed_page.dart';

void main() {
  testWidgets('First launch welcomes guests without presenting login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await tester.pumpWidget(const InElectionApp());
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(PhonePage), findsNothing);
  });
  testWidgets('Returning guest opens the feed directly', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    GoogleFonts.config.allowRuntimeFetching = false;
    await TokenStorage.init();
    await OnboardingStorage.init();
    await ThemeStorage.init();
    await tester.pumpWidget(const InElectionApp());
    await tester.pumpAndSettle();
    expect(find.byType(NewsFeedPage), findsOneWidget);
    expect(find.byType(PhonePage), findsNothing);
    expect(find.byType(WelcomePage), findsNothing);
  });
}

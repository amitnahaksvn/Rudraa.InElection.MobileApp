import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/theme/login_style.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/pages/otp_page.dart';
import 'package:in_election/features/auth/presentation/pages/phone_page.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> show(WidgetTester tester, Widget page, {required bool dark}) =>
      tester.pumpWidget(
        BlocProvider(
          create: (_) => AuthBloc(const AuthRepository(ApiClient())),
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: page,
          ),
        ),
      );

  Color headingColour(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  Color ground(WidgetTester tester) =>
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    final palette = dark ? LoginColors.dark : LoginColors.light;

    testWidgets('Sign in follows the $mode screen mode', (tester) async {
      await show(tester, const PhonePage(), dark: dark);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(ground(tester), palette.bg);
      expect(headingColour(tester, 'Sign in to Civix'), palette.text);
      // The status bar's icons read on the page, on iOS and Android alike.
      final overlay = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          )
          .value;
      expect(
        overlay.statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(
        overlay.statusBarBrightness,
        dark ? Brightness.dark : Brightness.light,
      );
    });

    testWidgets('The code page follows the $mode screen mode', (tester) async {
      await show(
        tester,
        const OtpPage(phoneNumber: '+919876543210'),
        dark: dark,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(ground(tester), palette.bg);
    });
  }

  test('Light mode is the light theme\'s own ink on its own ground', () {
    expect(LoginColors.light.bg, AppColors.bgLight);
    expect(LoginColors.light.text, AppColors.inkLight);
    expect(LoginColors.dark.bg, kLoginBg);
  });
}

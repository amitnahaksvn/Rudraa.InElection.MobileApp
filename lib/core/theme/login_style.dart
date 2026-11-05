import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../branding/app_brand.dart';
import 'app_backdrop.dart';
import 'app_colors.dart';

/// Shared visual language for the pre-auth flow (onboarding + login).
///
/// The language / welcome / phone / OTP screens all sit on the same dark
/// ground with a cyan glow behind the brand. These tokens and widgets keep that skin in
/// one place instead of duplicating it across every page.

// ── Palette ─────────────────────────────────────────────────────────────────
const kLoginText = Color(0xFFEAF4F8);
const kLoginTextSoft = Color(0xA8FFFFFF); // 65% white
const kLoginTextFaint = Color(0x61FFFFFF); // 38% white
const kLoginBorder = Color(0x26FFFFFF); // 15% white
const kLoginInputBg = Color(0x12FFFFFF); // 7% white
const kLoginSurface2 = Color(0x1AFFFFFF); // 10% white
const kLoginAccentBg = Color(0x383CCBDD);
const kAccent = Color(0xFF3CCBDD);
const kAccentStrong = Color(0xFF07759A);
const kLoginError = Color(0xFFEB6A6A);

const kOnAccent = Color(0xFF002331);

// ── Background ───────────────────────────────────────────────────────────────
/// The dark theme's navy, the colour of the background artwork, so signing
/// in feels like the same app.
const kLoginBg = Color(0xFF002336);

/// A soft cyan glow from the top of the screen, where the logo sits.
const loginGlow = RadialGradient(
  center: Alignment(0, -1.05),
  radius: 1.15,
  colors: [Color(0xFF0B5A78), Color(0x000B5A78)],
);

/// The pre-auth flow's colours in the reader's screen mode (You › Settings ›
/// Screen mode, or the phone's own when that is System).
///
/// The flow used to be dark whatever the setting, so signing in from a light
/// app dropped the reader onto a navy page. Dark mode keeps that ground and
/// its light text; light mode takes the light theme's own ink and teal on
/// its pale ground, so the sign-in pages read as the same app either way.
class LoginColors {
  final Color text;
  final Color textSoft;
  final Color textFaint;
  final Color border;
  final Color inputBg;
  final Color surface2;
  final Color accentBg;
  final Color accent;
  final Color onAccent;
  final Color bg;

  /// A dialog's own ground over the flow.
  final Color dialog;
  final Gradient glow;

  /// The status bar's and, on Android, the navigation bar's icons and
  /// colour, on iOS and Android alike.
  final SystemUiOverlayStyle overlay;

  const LoginColors._({
    required this.text,
    required this.textSoft,
    required this.textFaint,
    required this.border,
    required this.inputBg,
    required this.surface2,
    required this.accentBg,
    required this.accent,
    required this.onAccent,
    required this.bg,
    required this.dialog,
    required this.glow,
    required this.overlay,
  });

  static const dark = LoginColors._(
    text: kLoginText,
    textSoft: kLoginTextSoft,
    textFaint: kLoginTextFaint,
    border: kLoginBorder,
    inputBg: kLoginInputBg,
    surface2: kLoginSurface2,
    accentBg: kLoginAccentBg,
    accent: kAccent,
    onAccent: kOnAccent,
    bg: kLoginBg,
    dialog: Color(0xFF101D1E),
    glow: loginGlow,
    overlay: SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: kLoginBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  static const light = LoginColors._(
    text: AppColors.inkLight,
    textSoft: AppColors.inkSoftLight,
    textFaint: AppColors.inkFaintLight,
    border: AppColors.borderLight,
    inputBg: AppColors.surfaceLight,
    surface2: AppColors.surface2Light,
    accentBg: AppColors.accentSoftLight,
    accent: AppColors.accentLight,
    onAccent: AppColors.onAccentLight,
    bg: AppColors.bgLight,
    dialog: AppColors.surfaceLight,
    glow: RadialGradient(
      center: Alignment(0, -1.05),
      radius: 1.15,
      colors: [Color(0xFFCDEFF6), Color(0x00CDEFF6)],
    ),
    overlay: SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgLight,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  static LoginColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Full-bleed gradient shell + safe area. Every pre-auth page wraps its content
/// in this so the gradient, padding, and safe insets are consistent.
class LoginBackground extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const LoginBackground({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 26),
  });

  @override
  Widget build(BuildContext context) {
    final c = LoginColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.overlay,
      child: Scaffold(
        backgroundColor: c.bg,
        // The app's background artwork, in the reader's screen mode.
        body: AppBackdrop(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: c.glow),
            child: SafeArea(
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// The procedurally-drawn InElection logo mark + wordmark.
class BrandLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;

  const BrandLogo({super.key, this.size = 32, this.showWordmark = true});

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: kAccent,
              shape: BoxShape.circle,
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: size / 2,
            child: Container(
              decoration: BoxDecoration(
                color: kAccentStrong,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(size / 2),
                  bottomRight: Radius.circular(size / 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!showWordmark) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.28),
        Text(
          kAppName,
          style: GoogleFonts.inter(
            fontSize: size * 0.625,
            fontWeight: FontWeight.w700,
            color: LoginColors.of(context).text,
            letterSpacing: -0.02 * (size * 0.625),
          ),
        ),
      ],
    );
  }
}

/// The full-width accent button used across the flow, with a loading spinner
/// and a disabled (dimmed) state.
class LoginPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool enabled;

  const LoginPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.loading = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = LoginColors.of(context);
    final active = enabled && !loading;
    return GestureDetector(
      onTap: active ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: active ? c.accent : c.surface2,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: c.onAccent,
                ),
              )
            : Text(
                label,
                style: GoogleFonts.publicSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  // Dark on the dark mode's bright teal, where white is under
                  // 3:1; white on the light mode's deep teal.
                  color: active ? c.onAccent : c.textFaint,
                ),
              ),
      ),
    );
  }
}

/// Formats a stored phone number (`+91XXXXXXXXXX` or a raw 10-digit string)
/// as `+91 XXXXX XXXXX` for display in the confirm dialog and OTP screen.
String formatIndianPhone(String phone) {
  final raw = phone.replaceAll('+91', '').replaceAll(' ', '').trim();
  if (raw.length == 10) {
    return '+91 ${raw.substring(0, 5)} ${raw.substring(5)}';
  }
  return phone;
}

/// Shows a snackbar in the flow's error color. Keeps error styling identical
/// across the phone and OTP pages.
void showLoginError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: kLoginError),
  );
}

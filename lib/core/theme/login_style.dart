import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../branding/app_brand.dart';
import 'app_backdrop.dart';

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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: kLoginBg,
        body: DecoratedBox(
          // The app's background artwork, whatever the theme: these pages
          // are always on the dark ground.
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage(kAppBackgroundAsset),
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: loginGlow),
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
            color: kLoginText,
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
    final active = enabled && !loading;
    return GestureDetector(
      onTap: active ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: active ? kAccent : kLoginSurface2,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: kOnAccent,
                ),
              )
            : Text(
                label,
                style: GoogleFonts.publicSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  // Dark on teal: white on this teal is under 3:1.
                  color: active ? kOnAccent : kLoginTextFaint,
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

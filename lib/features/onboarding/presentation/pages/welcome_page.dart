import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/theme/login_style.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/pages/phone_page.dart';

/// Second onboarding screen (WhatsApp "Welcome" / Agree-and-continue, skinned).
/// A brand illustration + intro, a language chip that returns to the picker,
/// and the "Agree & Continue" button that marks onboarding done and moves the
/// user into the phone/OTP login.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  Future<void> _agree(BuildContext context) async {
    await OnboardingStorage.completeOnboarding();
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<AuthBloc>(),
          child: const PhonePage(),
        ),
      ),
    );
  }

  void _changeLanguage(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoginBackground(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          const _BrandIllustration(),
          const SizedBox(height: 36),
          Text(
            'Welcome to InElection',
            textAlign: TextAlign.center,
            style: GoogleFonts.publicSans(
              fontSize: 27,
              fontWeight: FontWeight.w700,
              color: kLoginText,
              letterSpacing: -0.02 * 27,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Clear-eyed analysis of India’s political media — who’s saying what, and where the coverage leans.',
            textAlign: TextAlign.center,
            style: GoogleFonts.publicSans(
              fontSize: 14.5,
              color: kLoginTextSoft,
              height: 1.5,
            ),
          ),
          const Spacer(flex: 3),
          LoginPrimaryButton(
            label: 'Agree & Continue',
            onTap: () => _agree(context),
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              style: GoogleFonts.publicSans(
                fontSize: 11.5,
                color: kLoginTextFaint,
                height: 1.47,
              ),
              children: const [
                TextSpan(
                  text: 'By tapping Agree & Continue, you accept our ',
                ),
                TextSpan(
                  text: 'Terms of Service',
                  style: TextStyle(color: kLoginTextSoft),
                ),
                TextSpan(text: ' and '),
                TextSpan(
                  text: 'Privacy Policy',
                  style: TextStyle(color: kLoginTextSoft),
                ),
                TextSpan(text: '.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          _LanguageChip(onTap: () => _changeLanguage(context)),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

/// Decorative concentric-ring motif with the InElection mark at its centre, drawn
/// with widgets so no image asset is needed.
class _BrandIllustration extends StatelessWidget {
  const _BrandIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 188,
      height: 188,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _ring(188, 0.08),
          _ring(140, 0.14),
          _ring(96, 0.22),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: kLoginAccentBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const BrandLogo(size: 40, showWordmark: false),
          ),
          // A couple of accent dots orbiting the rings for a touch of life.
          const Positioned(top: 14, right: 34, child: _Dot(6)),
          const Positioned(bottom: 22, left: 28, child: _Dot(9)),
          const Positioned(bottom: 52, right: 18, child: _Dot(4)),
        ],
      ),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: kAccent.withValues(alpha: opacity),
          width: 1.5,
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final double size;
  const _Dot(this.size);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: kAccent.withValues(alpha: 0.7),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  final VoidCallback onTap;
  const _LanguageChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final lang = OnboardingStorage.language;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: kLoginInputBg,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: kLoginBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 16, color: kLoginTextSoft),
            const SizedBox(width: 8),
            Text(
              lang.nativeName,
              style: GoogleFonts.publicSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: kLoginText,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down,
                size: 16, color: kLoginTextFaint),
          ],
        ),
      ),
    );
  }
}

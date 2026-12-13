import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/theme/login_style.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../settings/presentation/pages/terms_page.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'otp_page.dart';
import '../../../../core/utils/keyboard.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/header_buttons.dart';

class PhonePage extends StatefulWidget {
  const PhonePage({super.key});

  @override
  State<PhonePage> createState() => _PhonePageState();
}

class _PhonePageState extends State<PhonePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _otpOpen = false;
  late final TapGestureRecognizer _openTerms;
  late final TapGestureRecognizer _openPrivacy;

  @override
  void initState() {
    super.initState();
    // The button wakes up once the number is complete.
    _controller.addListener(() => setState(() {}));
    _openTerms = TapGestureRecognizer()
      ..onTap = () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const TermsPage()));
    _openPrivacy = TapGestureRecognizer()
      ..onTap = () => openCivicSource(context, kPrivacyPolicyUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _openTerms.dispose();
    _openPrivacy.dispose();
    super.dispose();
  }

  bool get _complete => _controller.text.trim().length == 10;

  String? _normalizedPhone() {
    final raw = _controller.text.trim().replaceAll(' ', '');
    if (raw.isEmpty) return null;
    return raw.startsWith('+') ? raw : '+91$raw';
  }

  /// WhatsApp-style confirmation before spending an OTP: show the number back
  /// to the user and let them edit it or proceed.
  Future<void> _confirmAndSubmit(BuildContext context) async {
    if (!_complete) return;
    final phone = _normalizedPhone();
    if (phone == null) return;
    _focus.unfocus();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmNumberDialog(phone: phone),
    );
    if (confirmed == true && context.mounted) {
      context.read<AuthBloc>().add(AuthPhoneSubmitted(phone));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.authenticated && !_otpOpen) {
          Navigator.of(context).pop(true);
          return;
        }
        if (state.status == AuthStatus.otpSent && !_otpOpen) {
          _otpOpen = true;
          Navigator.of(context)
              .push<bool>(
                MaterialPageRoute(
                  builder: (_) => OtpPage(phoneNumber: state.phoneNumber!),
                ),
              )
              .then((signedIn) {
                _otpOpen = false;
                if (signedIn == true && context.mounted) {
                  Navigator.of(context).pop(true);
                }
              });
        }
        if (state.status == AuthStatus.error) {
          showLoginError(
            context,
            state.errorMessage ?? tr('Something went wrong'),
          );
        }
      },
      child: LoginBackground(
        // Scrolls when the keyboard is up; otherwise fills the screen with
        // the button resting at the bottom.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: HeaderCloseButton(
                        tooltip: tr('Back to reading'),
                        color: lc.text,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Center(child: _BrandHero()),
                    const SizedBox(height: 26),
                    Text(
                      trf('Sign in to {app}', {'app': kAppName}),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.lora(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: lc.text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Always one line: on a narrow phone the row scales down
                    // rather than wrapping.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Benefit(
                            icon: Icons.balance_rounded,
                            label: tr('Every side'),
                          ),
                          SizedBox(width: 6),
                          _Benefit(
                            icon: Icons.timeline_rounded,
                            label: tr('Timelines'),
                          ),
                          SizedBox(width: 6),
                          _Benefit(
                            icon: Icons.map_outlined,
                            label: tr('Election map'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 34),
                    Text(
                      tr('Mobile number'),
                      style: GoogleFonts.publicSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: lc.textSoft,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _PhoneField(
                      controller: _controller,
                      focus: _focus,
                      onSubmit: () => _confirmAndSubmit(context),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: lc.textFaint,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            tr(
                              "We'll text you a 6-digit code to confirm it's you.",
                            ),
                            style: GoogleFonts.publicSans(
                              fontSize: 12.5,
                              color: lc.textFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    _NextButton(
                      enabled: _complete,
                      onTap: () => _confirmAndSubmit(context),
                    ),
                    const SizedBox(height: 14),
                    Text.rich(
                      TextSpan(
                        style: GoogleFonts.publicSans(
                          fontSize: 11.5,
                          color: lc.textFaint,
                          height: 1.5,
                        ),
                        children: [
                          TextSpan(
                            text: tr('By continuing, you agree to our '),
                          ),
                          TextSpan(
                            text: tr('Terms of Service'),
                            recognizer: _openTerms,
                            style: GoogleFonts.publicSans(
                              fontWeight: FontWeight.w600,
                              color: lc.textSoft,
                              decoration: TextDecoration.underline,
                              decorationColor: lc.textSoft,
                            ),
                          ),
                          TextSpan(text: tr(' and ')),
                          TextSpan(
                            text: tr('Privacy Policy'),
                            recognizer: _openPrivacy,
                            style: GoogleFonts.publicSans(
                              fontWeight: FontWeight.w600,
                              color: lc.textSoft,
                              decoration: TextDecoration.underline,
                              decorationColor: lc.textSoft,
                            ),
                          ),
                          TextSpan(
                            text: tr('. Message & data rates may apply.'),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(
                            tr('Continue as guest'),
                            style: GoogleFonts.publicSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: lc.textFaint,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app icon large, lit by a soft teal glow, with the tagline beneath.
class _BrandHero extends StatelessWidget {
  const _BrandHero();

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: lc.accent.withValues(alpha: 0.28),
                blurRadius: 40,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const AppLogo(size: 88, radius: 24),
        ),
        const SizedBox(height: 14),
        Text(
          kAppTagline,
          style: GoogleFonts.publicSans(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: lc.accent,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

/// One thing the app offers, as a small outlined pill.
class _Benefit extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Benefit({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: lc.inputBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: lc.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: lc.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.publicSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: lc.textSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSubmit;

  const _PhoneField({
    required this.controller,
    required this.focus,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    // The border lights up in the accent while the field has focus.
    return ListenableBuilder(
      listenable: focus,
      builder: (context, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 58,
        decoration: BoxDecoration(
          color: lc.inputBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: focus.hasFocus ? lc.accent : lc.border,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🇮🇳', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(
                    '+91',
                    style: GoogleFonts.publicSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: lc.text,
                    ),
                  ),
                ],
              ),
            ),
            Container(width: 1, height: 26, color: lc.border),
            Expanded(
              child: TextField(
                onTapOutside: dismissKeyboard,
                controller: controller,
                focusNode: focus,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 10,
                style: GoogleFonts.publicSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: lc.text,
                  letterSpacing: 0.06 * 18,
                ),
                cursorColor: lc.accent,
                decoration: InputDecoration(
                  hintText: '98765 43210',
                  hintStyle: GoogleFonts.publicSans(
                    fontSize: 18,
                    color: lc.textFaint,
                    letterSpacing: 0.06 * 18,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  counterText: '',
                ),
                onSubmitted: (_) => onSubmit(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool enabled;
  const _NextButton({required this.onTap, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        final loading = state.status == AuthStatus.loading;
        return LoginPrimaryButton(
          label: tr('Send OTP'),
          loading: loading,
          enabled: enabled,
          onTap: onTap,
        );
      },
    );
  }
}

/// The "You entered the phone number… Is this OK?" dialog, styled for the
/// dark-teal flow. Returns `true` when the user confirms.
class _ConfirmNumberDialog extends StatelessWidget {
  final String phone;
  const _ConfirmNumberDialog({required this.phone});

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return Dialog(
      backgroundColor: lc.dialog,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: lc.border, width: 1.5),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('You entered the phone number:'),
              style: GoogleFonts.publicSans(
                fontSize: 14,
                color: lc.textSoft,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              formatIndianPhone(phone),
              style: GoogleFonts.publicSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: lc.text,
                letterSpacing: 0.02 * 20,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('Is this OK, or would you like to edit the number?'),
              style: GoogleFonts.publicSans(
                fontSize: 13.5,
                color: lc.textSoft,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _DialogAction(
                  label: tr('Edit'),
                  color: lc.textSoft,
                  onTap: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 4),
                _DialogAction(
                  label: tr('OK'),
                  color: lc.accent,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogAction extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _DialogAction({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(56, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      child: Text(
        label,
        style: GoogleFonts.publicSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.04 * 14,
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/theme/login_style.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'otp_page.dart';

class PhonePage extends StatefulWidget {
  const PhonePage({super.key});

  @override
  State<PhonePage> createState() => _PhonePageState();
}

class _PhonePageState extends State<PhonePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _otpOpen = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  String? _normalizedPhone() {
    final raw = _controller.text.trim().replaceAll(' ', '');
    if (raw.isEmpty) return null;
    return raw.startsWith('+') ? raw : '+91$raw';
  }

  /// WhatsApp-style confirmation before spending an OTP: show the number back
  /// to the user and let them edit it or proceed.
  Future<void> _confirmAndSubmit(BuildContext context) async {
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
          showLoginError(context, state.errorMessage ?? 'Something went wrong');
        }
      },
      child: LoginBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to reading',
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close, color: kLoginText),
                ),
                const AppWordmark(logoSize: 36),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              'Enter your mobile\nnumber',
              style: GoogleFonts.publicSans(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: kLoginText,
                letterSpacing: -0.02 * 26,
                height: 1.23,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "We'll send a 6-digit OTP to verify your identity.",
              style: GoogleFonts.publicSans(
                fontSize: 14,
                color: kLoginTextSoft,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 26),
            Text(
              'MOBILE NUMBER',
              style: GoogleFonts.robotoMono(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: kLoginTextFaint,
                letterSpacing: 0.07 * 11,
              ),
            ),
            const SizedBox(height: 9),
            _PhoneField(
              controller: _controller,
              focus: _focus,
              onSubmit: () => _confirmAndSubmit(context),
            ),
            const SizedBox(height: 14),
            Text(
              'By tapping Next, you agree to our Terms of Service and Privacy Policy. Message & data rates may apply.',
              style: GoogleFonts.publicSans(
                fontSize: 11.5,
                color: kLoginTextFaint,
                height: 1.47,
              ),
            ),
            const Spacer(),
            _NextButton(onTap: () => _confirmAndSubmit(context)),
            if (kDebugMode) ...[
              const SizedBox(height: 12),
              Center(
                child: GestureDetector(
                  onTap: () => context.read<AuthBloc>().add(
                    const AuthDevBypassRequested(),
                  ),
                  child: Text(
                    'Skip for now (dev)',
                    style: GoogleFonts.publicSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: kLoginTextFaint,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 32),
          ],
        ),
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
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: kLoginInputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kLoginBorder, width: 1.5),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🇮🇳', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Text(
                  '+91',
                  style: GoogleFonts.publicSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kLoginText,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 16,
                  color: kLoginTextFaint,
                ),
              ],
            ),
          ),
          Container(width: 1.5, height: double.infinity, color: kLoginBorder),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focus,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              style: GoogleFonts.publicSans(
                fontSize: 17,
                fontWeight: FontWeight.w500,
                color: kLoginText,
                letterSpacing: 0.03 * 17,
              ),
              cursorColor: kAccent,
              decoration: InputDecoration(
                hintText: '98765 43210',
                hintStyle: GoogleFonts.publicSans(
                  fontSize: 17,
                  color: kLoginTextFaint,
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
    );
  }
}

class _NextButton extends StatelessWidget {
  final VoidCallback onTap;
  const _NextButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        final loading = state.status == AuthStatus.loading;
        return LoginPrimaryButton(
          label: 'Next',
          loading: loading,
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
    return Dialog(
      backgroundColor: const Color(0xFF141A24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kLoginBorder, width: 1.5),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You entered the phone number:',
              style: GoogleFonts.publicSans(
                fontSize: 14,
                color: kLoginTextSoft,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              formatIndianPhone(phone),
              style: GoogleFonts.publicSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: kLoginText,
                letterSpacing: 0.02 * 20,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Is this OK, or would you like to edit the number?',
              style: GoogleFonts.publicSans(
                fontSize: 13.5,
                color: kLoginTextSoft,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _DialogAction(
                  label: 'Edit',
                  color: kLoginTextSoft,
                  onTap: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 4),
                _DialogAction(
                  label: 'OK',
                  color: kAccent,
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

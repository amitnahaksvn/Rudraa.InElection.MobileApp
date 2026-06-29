import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'otp_page.dart';

// Style B colors (dark gradient login)
const _kLoginText = Color(0xFFEAECEF);
const _kLoginTextSoft = Color(0xA8FFFFFF);   // 65% white
const _kLoginTextFaint = Color(0x61FFFFFF);  // 38% white
const _kLoginBorder = Color(0x26FFFFFF);     // 15% white
const _kLoginInputBg = Color(0x12FFFFFF);    // 7% white
const _kAccent = Color(0xFF2BB6B0);
const _kAccentStrong = Color(0xFF0A6E6B);

class PhonePage extends StatefulWidget {
  const PhonePage({super.key});

  @override
  State<PhonePage> createState() => _PhonePageState();
}

class _PhonePageState extends State<PhonePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final raw = _controller.text.trim().replaceAll(' ', '');
    if (raw.isEmpty) return;
    final phone = raw.startsWith('+') ? raw : '+91$raw';
    context.read<AuthBloc>().add(AuthPhoneSubmitted(phone));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.otpSent) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BlocProvider.value(
                value: context.read<AuthBloc>(),
                child: OtpPage(phoneNumber: state.phoneNumber!),
              ),
            ),
          );
        }
        if (state.status == AuthStatus.error) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'Something went wrong'),
              backgroundColor: const Color(0xFFEB6A6A),
            ),
          );
        }
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.34, -0.94),
              end: Alignment(0.34, 0.94),
              colors: [Color(0xFF0A5550), Color(0xFF0D1420)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const _Logo(),
                  const SizedBox(height: 26),
                  Text(
                    'Enter your mobile\nnumber',
                    style: GoogleFonts.publicSans(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: _kLoginText,
                      letterSpacing: -0.02 * 26,
                      height: 1.23,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "We'll send a 6-digit OTP to verify your identity.",
                    style: GoogleFonts.publicSans(
                      fontSize: 14,
                      color: _kLoginTextSoft,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'MOBILE NUMBER',
                    style: GoogleFonts.robotoMono(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _kLoginTextFaint,
                      letterSpacing: 0.07 * 11,
                    ),
                  ),
                  const SizedBox(height: 9),
                  _PhoneFieldB(
                    controller: _controller,
                    focus: _focus,
                    onSubmit: () => _submit(context),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'By tapping Next, you agree to our Terms of Service and Privacy Policy. Message & data rates may apply.',
                    style: GoogleFonts.publicSans(
                      fontSize: 11.5,
                      color: _kLoginTextFaint,
                      height: 1.47,
                    ),
                  ),
                  const Spacer(),
                  _NextButton(onTap: () => _submit(context)),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 32,
          height: 32,
          child: Stack(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: _kAccent,
                  shape: BoxShape.circle,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 16,
                child: Container(
                  decoration: const BoxDecoration(
                    color: _kAccentStrong,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 9),
        Text(
          'Janmat',
          style: GoogleFonts.publicSans(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: _kLoginText,
            letterSpacing: -0.02 * 20,
          ),
        ),
      ],
    );
  }
}

class _PhoneFieldB extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSubmit;

  const _PhoneFieldB({
    required this.controller,
    required this.focus,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: _kLoginInputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kLoginBorder, width: 1.5),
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
                    color: _kLoginText,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.keyboard_arrow_down,
                    size: 16, color: _kLoginTextFaint),
              ],
            ),
          ),
          Container(width: 1.5, height: double.infinity, color: _kLoginBorder),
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
                color: _kLoginText,
                letterSpacing: 0.03 * 17,
              ),
              cursorColor: _kAccent,
              decoration: InputDecoration(
                hintText: '98765 43210',
                hintStyle: GoogleFonts.publicSans(
                  fontSize: 17,
                  color: _kLoginTextFaint,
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
        return GestureDetector(
          onTap: loading ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: loading ? _kAccent.withValues(alpha: 0.6) : _kAccent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Next',
                    style: GoogleFonts.publicSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        );
      },
    );
  }
}

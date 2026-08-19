import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/theme/login_style.dart';
import '../../../news/presentation/pages/news_feed_page.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class OtpPage extends StatefulWidget {
  final String phoneNumber;
  const OtpPage({super.key, required this.phoneNumber});

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final _controller = TextEditingController();
  int _secondsLeft = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 0) {
        t.cancel();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final code = _controller.text.trim();
    if (code.length < 4) return;
    context.read<AuthBloc>().add(AuthOtpSubmitted(widget.phoneNumber, code));
  }

  void _resend(BuildContext context) {
    _controller.clear();
    context.read<AuthBloc>().add(AuthPhoneSubmitted(widget.phoneNumber));
    _startCountdown();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.authenticated) {
          // Own the OTP → home hand-off from the page itself rather than
          // relying on the pre-auth gate's listener firing while this route
          // is on top of it.
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const NewsFeedPage()),
            (_) => false,
          );
          return;
        }
        if (state.status == AuthStatus.error) {
          _controller.clear();
          showLoginError(context, state.errorMessage ?? 'Verification failed');
        }
      },
      child: LoginBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            // Back button + brand
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: kLoginSurface2,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 14,
                      color: kLoginTextSoft,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const AppWordmark(logoSize: 34),
              ],
            ),
            const SizedBox(height: 18),
            // Phone icon in accent box
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: kLoginAccentBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.smartphone_outlined,
                size: 26,
                color: kAccent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Verify your number',
              style: GoogleFonts.publicSans(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: kLoginText,
                letterSpacing: -0.02 * 26,
                height: 1.23,
              ),
            ),
            const SizedBox(height: 8),
            RichText(
              text: TextSpan(
                style: GoogleFonts.publicSans(
                  fontSize: 14,
                  color: kLoginTextSoft,
                  height: 1.5,
                ),
                children: [
                  const TextSpan(text: 'OTP sent to '),
                  TextSpan(
                    text: formatIndianPhone(widget.phoneNumber),
                    style: GoogleFonts.publicSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: kLoginText,
                    ),
                  ),
                  WidgetSpan(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          'Edit',
                          style: GoogleFonts.publicSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: kAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            _OtpBoxes(controller: _controller),
            const SizedBox(height: 16),
            // Resend row
            Center(
              child: _secondsLeft > 0
                  ? RichText(
                      text: TextSpan(
                        style: GoogleFonts.publicSans(
                          fontSize: 13,
                          color: kLoginTextFaint,
                        ),
                        children: [
                          const TextSpan(text: 'Resend OTP in '),
                          TextSpan(
                            text:
                                '${(_secondsLeft ~/ 60).toString().padLeft(1, '0')}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                            style: GoogleFonts.robotoMono(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: kLoginTextSoft,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GestureDetector(
                      onTap: () => _resend(context),
                      child: Text(
                        'Resend OTP',
                        style: GoogleFonts.publicSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: kAccent,
                        ),
                      ),
                    ),
            ),
            const Spacer(),
            _VerifyButton(
              controller: _controller,
              onTap: () => _submit(context),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _OtpBoxes extends StatelessWidget {
  final TextEditingController controller;
  const _OtpBoxes({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final text = value.text;
        return Stack(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(6, (i) {
                final filled = i < text.length;
                final isActive = i == text.length;
                return Container(
                  width: 44,
                  height: 54,
                  decoration: BoxDecoration(
                    color: kLoginInputBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isActive
                          ? kAccent
                          : filled
                              ? kAccent.withValues(alpha: 0.5)
                              : kLoginBorder,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: filled
                      ? Text(
                          text[i],
                          style: GoogleFonts.publicSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: kLoginText,
                          ),
                        )
                      : isActive
                          ? _BlinkingCursor()
                          : null,
                );
              }),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0.01,
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 6,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 2,
        height: 24,
        decoration: BoxDecoration(
          color: kAccent,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _VerifyButton extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onTap;
  const _VerifyButton({required this.controller, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        final loading = state.status == AuthStatus.verifying;
        return ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final ready = value.text.length >= 4;
            return LoginPrimaryButton(
              label: 'Verify & Sign in',
              loading: loading,
              enabled: ready,
              onTap: onTap,
            );
          },
        );
      },
    );
  }
}

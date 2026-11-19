import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/theme/login_style.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../../../../core/utils/keyboard.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../profile/presentation/profile_after_sign_in.dart';

/// How many digits the code has: the Verify button is ready at this many, and
/// the code is sent as the last one is typed.
const int kOtpLength = 6;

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

  /// Whether the code in the box has been sent already, so the sixth digit
  /// sends it once and a rebuild or a held key does not send it again.
  bool _sent = false;

  /// Set once sign-in has gone through, so it is finished only once.
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sendWhenComplete);
    _startCountdown();
  }

  void _sendWhenComplete() {
    final length = _controller.text.trim().length;
    if (length < kOtpLength) {
      _sent = false;
      return;
    }
    if (_sent || !mounted) return;
    _sent = true;
    _submit(context);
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
    _controller.removeListener(_sendWhenComplete);
    _controller.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final code = _controller.text.trim();
    if (code.length < kOtpLength) return;
    context.read<AuthBloc>().add(AuthOtpSubmitted(widget.phoneNumber, code));
  }

  /// Signed in: someone new is asked for their name, gender and date of birth
  /// (they may skip), and then the sign-in pages close.
  Future<void> _finishSignIn(BuildContext context) async {
    if (_finishing) return;
    _finishing = true;
    await offerProfileAfterSignIn(context);
    if (context.mounted) Navigator.of(context).pop(true);
  }

  void _resend(BuildContext context) {
    _controller.clear();
    context.read<AuthBloc>().add(AuthPhoneSubmitted(widget.phoneNumber));
    _startCountdown();
  }

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.authenticated) {
          _finishSignIn(context);
          return;
        }
        if (state.status == AuthStatus.error) {
          _controller.clear();
          showLoginError(
            context,
            state.errorMessage ?? tr('Verification failed'),
          );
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
                    decoration: BoxDecoration(
                      color: lc.surface2,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      size: 14,
                      color: lc.textSoft,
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
                color: lc.accentBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.smartphone_outlined,
                size: 26,
                color: lc.accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tr('Verify your number'),
              style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: lc.text,
                letterSpacing: -0.02 * 26,
                height: 1.23,
              ),
            ),
            const SizedBox(height: 8),
            RichText(
              text: TextSpan(
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: lc.textSoft,
                  height: 1.5,
                ),
                children: [
                  TextSpan(text: tr('OTP sent to ')),
                  TextSpan(
                    text: formatIndianPhone(widget.phoneNumber),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: lc.text,
                    ),
                  ),
                  WidgetSpan(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          tr('Edit'),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: lc.accent,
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
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: lc.textFaint,
                        ),
                        children: [
                          TextSpan(text: tr('Resend OTP in ')),
                          TextSpan(
                            text:
                                '${(_secondsLeft ~/ 60).toString().padLeft(1, '0')}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                            style: GoogleFonts.robotoMono(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: lc.textSoft,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GestureDetector(
                      onTap: () => _resend(context),
                      child: Text(
                        tr('Resend OTP'),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: lc.accent,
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
    final lc = LoginColors.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final text = value.text;
        return Stack(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(kOtpLength, (i) {
                final filled = i < text.length;
                final isActive = i == text.length;
                return Container(
                  width: 44,
                  height: 54,
                  decoration: BoxDecoration(
                    color: lc.inputBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isActive
                          ? lc.accent
                          : filled
                          ? lc.accent.withValues(alpha: 0.5)
                          : lc.border,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: filled
                      ? Text(
                          text[i],
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: lc.text,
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
                  onTapOutside: dismissKeyboard,
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: kOtpLength,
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
    final lc = LoginColors.of(context);
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 2,
        height: 24,
        decoration: BoxDecoration(
          color: lc.accent,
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
            final ready = value.text.trim().length >= kOtpLength;
            return LoginPrimaryButton(
              label: tr('Verify & Sign in'),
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

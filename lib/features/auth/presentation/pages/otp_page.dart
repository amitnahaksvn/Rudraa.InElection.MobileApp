import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final code = _controller.text.trim();
    if (code.length < 4) return;
    context.read<AuthBloc>().add(
          AuthOtpSubmitted(widget.phoneNumber, code),
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.error) {
          _controller.clear();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'Verification failed'),
              backgroundColor: AppColors.falseColorLight,
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                _BackButton(colors: colors),
                const SizedBox(height: 48),
                Text('Verify your\nnumber',
                    style: AppTypography.display(colors.ink)),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    style: AppTypography.body(colors.inkSoft),
                    children: [
                      const TextSpan(text: 'Code sent to '),
                      TextSpan(
                        text: widget.phoneNumber,
                        style: AppTypography.bodyMed(colors.ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                _OtpField(
                  controller: _controller,
                  colors: colors,
                  onSubmit: () => _submit(context),
                ),
                const SizedBox(height: 16),
                _ResendRow(colors: colors, phoneNumber: widget.phoneNumber),
                const Spacer(),
                _VerifyButton(
                  colors: colors,
                  onTap: () => _submit(context),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final AppColorScheme colors;
  const _BackButton({required this.colors});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.arrow_back_ios_new, size: 16, color: colors.inkSoft),
          const SizedBox(width: 4),
          Text('Back', style: AppTypography.body(colors.inkSoft)),
        ],
      ),
    );
  }
}

class _OtpField extends StatelessWidget {
  final TextEditingController controller;
  final AppColorScheme colors;
  final VoidCallback onSubmit;

  const _OtpField({
    required this.controller,
    required this.colors,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 6,
        textAlign: TextAlign.center,
        style: AppTypography.headline(colors.ink, size: 28).copyWith(
          letterSpacing: 14,
        ),
        decoration: InputDecoration(
          hintText: '······',
          hintStyle: AppTypography.headline(colors.inkFaint, size: 28).copyWith(
            letterSpacing: 14,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 20,
          ),
          counterText: '',
        ),
        onSubmitted: (_) => onSubmit(),
      ),
    );
  }
}

class _ResendRow extends StatelessWidget {
  final AppColorScheme colors;
  final String phoneNumber;

  const _ResendRow({required this.colors, required this.phoneNumber});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text("Didn't get a code? ", style: AppTypography.caption(colors.inkSoft)),
        GestureDetector(
          onTap: () => context
              .read<AuthBloc>()
              .add(AuthPhoneSubmitted(phoneNumber)),
          child: Text(
            'Resend',
            style: AppTypography.caption(colors.accent).copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _VerifyButton extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _VerifyButton({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        final loading = state.status == AuthStatus.verifying;
        return GestureDetector(
          onTap: loading ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: double.infinity,
            height: 54,
            decoration: BoxDecoration(
              color: loading
                  ? colors.accent.withValues(alpha: 0.6)
                  : colors.accent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: colors.onAccent,
                    ),
                  )
                : Text(
                    'Verify & Continue',
                    style: AppTypography.bodyMed(colors.onAccent),
                  ),
          ),
        );
      },
    );
  }
}

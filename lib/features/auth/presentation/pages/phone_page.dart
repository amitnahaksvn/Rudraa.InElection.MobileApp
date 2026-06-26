import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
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
    final colors = AppColorScheme.light;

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
                const SizedBox(height: 72),
                _Logo(colors: colors),
                const SizedBox(height: 48),
                Text('Enter your\nphone number',
                    style: AppTypography.display(colors.ink)),
                const SizedBox(height: 8),
                Text(
                  "We'll send a one-time code to verify you.",
                  style: AppTypography.body(colors.inkSoft),
                ),
                const SizedBox(height: 36),
                _PhoneField(
                  controller: _controller,
                  focus: _focus,
                  colors: colors,
                  onSubmit: () => _submit(context),
                ),
                const Spacer(),
                _SubmitButton(colors: colors, onTap: () => _submit(context)),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  final AppColorScheme colors;
  const _Logo({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: colors.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text('InElection', style: AppTypography.bodyMed(colors.ink, size: 18)),
      ],
    );
  }
}

class _PhoneField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final AppColorScheme colors;
  final VoidCallback onSubmit;

  const _PhoneField({
    required this.controller,
    required this.focus,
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
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('+91', style: AppTypography.bodyMed(colors.inkSoft)),
          ),
          Container(width: 1, height: 24, color: colors.border),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focus,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              style: AppTypography.bodyMed(colors.ink),
              decoration: InputDecoration(
                hintText: '98765 43210',
                hintStyle: AppTypography.body(colors.inkFaint),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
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

class _SubmitButton extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _SubmitButton({required this.colors, required this.onTap});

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
            height: 54,
            decoration: BoxDecoration(
              color: loading ? colors.accent.withValues(alpha: 0.6) : colors.accent,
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
                    'Send OTP',
                    style: AppTypography.bodyMed(colors.onAccent),
                  ),
          ),
        );
      },
    );
  }
}

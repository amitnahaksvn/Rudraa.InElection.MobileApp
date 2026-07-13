import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ReelProgressDots extends StatelessWidget {
  final int count;
  final int activeIndex;
  final AppColorScheme colors;

  const ReelProgressDots({
    super.key,
    required this.count,
    required this.activeIndex,
    required this.colors,
  });

  // The feed is effectively endless, so cap the dots to a small window that
  // slides with the active card — one dot per card would overflow the screen.
  static const int _maxDots = 9;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final visible = count < _maxDots ? count : _maxDots;
    // Keep the active dot centred where possible, clamped to the ends.
    var start = activeIndex - visible ~/ 2;
    if (start < 0) start = 0;
    if (start + visible > count) start = count - visible;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(visible, (k) {
        final i = start + k;
        final active = i == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeInOut,
          width: 3,
          height: active ? 22 : 7,
          margin: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            color: active
                ? colors.accent
                : colors.ink.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

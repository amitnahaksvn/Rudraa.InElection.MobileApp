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

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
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

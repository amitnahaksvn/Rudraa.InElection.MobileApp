import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/leaning_data.dart';

class LeaningBar extends StatelessWidget {
  final LeaningData leaning;
  final AppColorScheme colors;
  final bool animate;

  const LeaningBar({
    super.key,
    required this.leaning,
    required this.colors,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              leaning.dominantLabel,
              style: AppTypography.bodyMed(colors.accent, size: 13),
            ),
            const SizedBox(width: 6),
            Text(
              '· ${leaning.sources} outlets',
              style: AppTypography.mono(colors.inkFaint, size: 11),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                _AnimatedBar(
                  targetFlex: leaning.left,
                  color: colors.left,
                  animate: animate,
                ),
                _AnimatedBar(
                  targetFlex: leaning.center,
                  color: colors.center,
                  animate: animate,
                ),
                _AnimatedBar(
                  targetFlex: leaning.right,
                  color: colors.right,
                  animate: animate,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'L ${leaning.left}',
              style: AppTypography.data(colors.left, size: 13),
            ),
            const SizedBox(width: 14),
            Text(
              'C ${leaning.center}',
              style: AppTypography.data(colors.center, size: 13),
            ),
            const SizedBox(width: 14),
            Text(
              'R ${leaning.right}',
              style: AppTypography.data(colors.right, size: 13),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnimatedBar extends StatefulWidget {
  final int targetFlex;
  final Color color;
  final bool animate;

  const _AnimatedBar({
    required this.targetFlex,
    required this.color,
    required this.animate,
  });

  @override
  State<_AnimatedBar> createState() => _AnimatedBarState();
}

class _AnimatedBarState extends State<_AnimatedBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _widthAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _widthAnim = Tween<double>(
      begin: 0,
      end: widget.targetFlex.toDouble(),
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    if (widget.animate) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) _ctrl.forward();
      });
    } else {
      _ctrl.value = 1.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _widthAnim,
      builder: (_, _) => Expanded(
        flex: _widthAnim.value.round().clamp(0, 100),
        child: Container(color: widget.color),
      ),
    );
  }
}

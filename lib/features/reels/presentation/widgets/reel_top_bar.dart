import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';

class ReelTopBar extends StatelessWidget {
  final AppColorScheme colors;
  final bool isDark;

  const ReelTopBar({super.key, required this.colors, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return Container(
      // Height = status bar + 46px content row + 10px bottom fade buffer
      height: topPad + 56,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.bg.withValues(alpha: 0.72),
            colors.bg.withValues(alpha: 0),
          ],
        ),
      ),
      padding: EdgeInsets.only(
        top: topPad + 6,
        bottom: 4,
        left: 18,
        right: 16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Logo
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.7),
                      blurRadius: 10,
                    )
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Text(
                'InElection',
                style: AppTypography.headline(colors.ink, size: 16),
              ),
            ],
          ),
          // Following / For You tabs
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Following',
                  style: AppTypography.bodyMed(
                    colors.ink.withValues(alpha: 0.5),
                    size: 14,
                  ),
                ),
                const SizedBox(width: 18),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'For You',
                      style: AppTypography.bodyMed(colors.ink, size: 14),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 2.5,
                      width: 48,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Theme toggle
          GestureDetector(
            onTap: () => context.read<ReelBloc>().add(const ReelThemeToggled()),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(
                isDark ? Icons.wb_sunny_outlined : Icons.nightlight_round,
                color: colors.ink,
                size: 21,
              ),
            ),
          ),
          // Search
          SizedBox(
            width: 38,
            height: 38,
            child: Icon(Icons.search, color: colors.ink, size: 22),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';

/// The feed header: brand mark and the light/dark toggle.
///
/// The "Following / For You" tabs and the search icon that used to live here are
/// gone: neither was wired to anything, so both invited taps that did nothing.
/// Search returns once it can actually filter the feed by title and summary.
class ReelTopBar extends StatelessWidget {
  final AppColorScheme colors;
  final bool isDark;

  const ReelTopBar({super.key, required this.colors, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return Container(
      // Solid rather than the old gradient scrim: the header now sits above the
      // list instead of floating over a full-bleed photo, so there is nothing to
      // fade into and the label contrast is fixed instead of photo-dependent.
      color: colors.bg,
      padding: EdgeInsets.only(
        top: topPad + 8,
        bottom: 10,
        left: 18,
        right: 10,
      ),
      child: Row(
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
          const SizedBox(width: 8),
          Text(
            'InElection',
            style: AppTypography.headline(colors.ink, size: 17),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.read<ReelBloc>().add(const ReelThemeToggled()),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(
                isDark ? Icons.wb_sunny_outlined : Icons.nightlight_round,
                color: colors.inkSoft,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
